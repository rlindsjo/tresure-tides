extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const HOME: Vector2i = Vector2i(0, 1)


func _voyage() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[HOME, Vector2i(11, 1)] as Array[Vector2i])
	return Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])


func _full_sloop(v: Voyage) -> Ship:
	var ship: Ship = v.get_state().first_ship_of(1)
	ship.cargo = ["wood", "fish", "wood"] as Array[String]
	ship.purse = 4
	return ship


func test_full_sloop_with_purse_banks_in_forty_ticks_one_item_every_ten() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _full_sloop(v)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 40)
	var banked: Array[GameEvent] = SimHelpers.of_type(events, BankingSystem.EVENT_ITEM_BANKED)
	assert_eq(banked.size(), 4)
	var ticks: Array[int] = []
	var items: Array[String] = []
	for e: GameEvent in banked:
		ticks.append(e.tick)
		items.append(e.data["item"])
	assert_eq(ticks, [9, 19, 29, 39] as Array[int])
	assert_eq(items, ["wood", "fish", "wood", "gold"] as Array[String])
	assert_eq(banked[3].data["amount"], 4)
	var c: Captain = v.get_state().get_captain(1)
	assert_eq([c.banked_wood, c.banked_fish, c.banked_gold], [2, 1, 4])
	assert_true(ship.cargo.is_empty())
	assert_eq(ship.purse, 0)
	var done: Array[GameEvent] = SimHelpers.of_type(events, BankingSystem.EVENT_BANKING_DONE)
	assert_eq(done.size(), 1)
	assert_eq(done[0].tick, 39)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)


func test_each_item_lands_at_once_not_at_the_end() -> void:
	var v: Voyage = _voyage()
	_full_sloop(v)
	SimHelpers.step_n(v, 9)
	assert_eq(v.get_state().get_captain(1).banked_wood, 0)
	v.step()
	assert_eq(v.get_state().get_captain(1).banked_wood, 1)
	assert_eq(v.get_state().ships[0].cargo.size(), 2)
	assert_eq(v.get_state().ships[0].purse, 4)


func test_purse_only_is_one_item() -> void:
	var v: Voyage = _voyage()
	v.get_state().ships[0].purse = 7
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)
	assert_eq(SimHelpers.of_type(events, BankingSystem.EVENT_ITEM_BANKED).size(), 1)
	assert_eq(SimHelpers.of_type(events, BankingSystem.EVENT_BANKING_DONE).size(), 1)
	assert_eq(v.get_state().get_captain(1).banked_gold, 7)


func test_empty_ship_at_home_does_nothing() -> void:
	var v: Voyage = _voyage()
	var events: Array[GameEvent] = SimHelpers.run_events(v, 50)
	assert_eq(events.size(), 0)
	assert_eq(v.get_state().ships[0].action_kind, Ship.ActionKind.NONE)


func test_leaving_mid_banking_keeps_the_rest_on_board() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _full_sloop(v)
	SimHelpers.step_n(v, 25)  # two items banked, 5 ticks into the third
	assert_eq(ship.cargo, ["wood"] as Array[String])
	ship.path = [Vector2i(3, 1)] as Array[Vector2i]
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	assert_eq(ship.cargo, ["wood"] as Array[String])
	assert_eq(ship.purse, 4)
	assert_eq(SimHelpers.of_type(events, BankingSystem.EVENT_BANKING_DONE).size(), 0)
	assert_eq(v.get_state().get_captain(1).banked_wood, 1)
	assert_eq(v.get_state().get_captain(1).banked_fish, 1)


func test_coming_back_restarts_the_ten_tick_count() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _full_sloop(v)
	SimHelpers.step_n(v, 5)
	SimHelpers.put(v, 1, Vector2i(3, 1))
	v.step()
	assert_eq(ship.action_progress_ticks, 0)
	SimHelpers.put(v, 1, HOME)
	SimHelpers.step_n(v, 9)
	assert_eq(v.get_state().get_captain(1).banked_wood, 0)
	v.step()
	assert_eq(v.get_state().get_captain(1).banked_wood, 1)


func test_moving_ship_passing_over_the_dock_does_not_bank() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _full_sloop(v)
	ship.path = [Vector2i(0, 1), Vector2i(8, 1)] as Array[Vector2i]
	SimHelpers.step_n(v, 5)
	assert_eq(ship.cargo.size(), 3)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)


func test_banking_only_happens_at_the_captains_own_home_dock() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(11, 1))  # captain 2's dock
	ship.cargo = ["wood"] as Array[String]
	ship.purse = 3
	SimHelpers.step_n(v, 100)
	assert_eq(ship.cargo.size(), 1)
	assert_eq(v.get_state().get_captain(1).banked_wood, 0)
	assert_eq(v.get_state().get_captain(2).banked_wood, 0)


func test_two_captains_bank_independently_at_their_own_docks() -> void:
	var v: Voyage = _voyage()
	v.get_state().ships[0].cargo = ["wood"] as Array[String]
	v.get_state().ships[1].cargo = ["fish"] as Array[String]
	SimHelpers.step_n(v, 10)
	assert_eq(v.get_state().get_captain(1).banked_wood, 1)
	assert_eq(v.get_state().get_captain(2).banked_fish, 1)


func test_full_galleon_takes_five_and_a_half_seconds() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [HOME] as Array[Vector2i])
	var v: Voyage = Voyage.create(m, 1, 100.0, [ShipClass.Kind.GALLEON] as Array[int])
	var ship: Ship = v.get_state().ships[0]
	for i: int in 10:
		ship.cargo.append("wood")
	ship.purse = 1
	var events: Array[GameEvent] = SimHelpers.run_events(v, 110)
	var done: Array[GameEvent] = SimHelpers.of_type(events, BankingSystem.EVENT_BANKING_DONE)
	assert_eq(done.size(), 1)
	assert_eq(done[0].tick, 109)
