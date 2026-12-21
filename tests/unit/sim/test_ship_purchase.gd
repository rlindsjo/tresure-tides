extends GutTest
## Buying ships: the rules and their reason order, placement, events, fog,
## serialisation, determinism and replay.

const SLOOP: int = ShipClass.Kind.SLOOP
const HOME_1: Vector2i = Vector2i(0, 0)
const HOME_2: Vector2i = Vector2i(0, 11)
const DOCK_1: Vector2i = Vector2i(5, 8)
const DOCK_2: Vector2i = Vector2i(9, 8)
const BUYER: int = 3  ## captain 1's starting ship
const RIVAL_SHIP: int = 4


## 12x12 sea, captains 1 and 2 (ships 3 and 4), harbour islands 1 (dock
## DOCK_1) and 2 (dock DOCK_2). Island 1 belongs to captain 1; island 2 is
## unclaimed. Ship 3 sits stopped on island 1's dock with 10 gold.
func _voyage(land: Array[Vector2i] = []) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 12),
		[HOME_1, HOME_2] as Array[Vector2i])
	for cell: Vector2i in land:
		m.set_kind(cell, TileKind.Kind.ROCK)
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 10), DOCK_1),
		SimHelpers.harbour(2, Vector2i(9, 10), DOCK_2)] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])
	v.get_state().get_claim(1).owner = 1
	var ship: Ship = v.get_state().get_ship(BUYER)
	ship.position = Vector2(DOCK_1) + Vector2(0.5, 0.5)
	ship.purse = 10
	return v


func _buy(captain_id: int, ship_id: int, tick: int = 0) -> BuyShipCommand:
	var c := BuyShipCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id
	c.tick = tick
	return c


func _buy_now(v: Voyage, captain_id: int = 1, ship_id: int = BUYER) -> Array[GameEvent]:
	v.submit(_buy(captain_id, ship_id, v.get_state().tick))
	return SimHelpers.run_events(v, 1)


func _reasons(events: Array[GameEvent]) -> Array:
	var out: Array = []
	for e: GameEvent in SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED):
		out.append(e.data["reason"])
	return out


func _assert_rejected(v: Voyage, reason: String, captain_id: int = 1, ship_id: int = BUYER) -> void:
	var before: int = v.get_state().ships.size()
	var events: Array[GameEvent] = _buy_now(v, captain_id, ship_id)
	assert_eq(_reasons(events), [reason])
	var rejected: GameEvent = SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED)[0]
	assert_eq(rejected.data["ship_id"], ship_id)
	assert_eq(rejected.data["command"], "buy_ship")
	assert_eq(v.get_state().ships.size(), before)
	assert_eq(SimHelpers.of_type(events, ShipPurchase.EVENT_SHIP_BOUGHT).size(), 0)


# --- success -----------------------------------------------------------------

func test_valid_purchase_spends_the_price_and_places_the_ship_north_of_the_dock() -> void:
	var v: Voyage = _voyage()
	var events: Array[GameEvent] = _buy_now(v)
	var s: VoyageState = v.get_state()
	assert_eq(s.get_ship(BUYER).purse, 0)
	assert_eq(s.ships.size(), 3)
	var bought: Ship = s.ships_of(1)[1]
	assert_eq(bought.id, 5)
	assert_gt(bought.id, 4)
	assert_eq(bought.captain_id, 1)
	assert_eq(bought.ship_class, FleetRules.BUYABLE_CLASS)
	assert_eq(bought.cell(), Vector2i(5, 7))
	assert_eq(bought.position, Vector2(5.5, 7.5))
	assert_eq(bought.heading, s.get_ship(BUYER).heading)
	assert_eq(bought.cargo.size(), 0)
	assert_eq(bought.purse, 0)
	assert_true(bought.path.is_empty())
	assert_eq(bought.order_kind, Ship.OrderKind.NONE)
	assert_eq(bought.action_kind, Ship.ActionKind.NONE)
	var evs: Array[GameEvent] = SimHelpers.of_type(events, ShipPurchase.EVENT_SHIP_BOUGHT)
	assert_eq(evs.size(), 1)
	assert_eq(evs[0].tick, 0)
	assert_eq(evs[0].data, {"captain_id": 1, "ship_id": 5, "buyer_ship_id": BUYER,
		"island_id": 1, "price": 10, "cell": [5, 7]})
	assert_eq(_reasons(events), [])


func test_ships_stay_sorted_by_id_after_a_purchase() -> void:
	var v: Voyage = _voyage()
	_buy_now(v)
	var ids: Array[int] = []
	for ship: Ship in v.get_state().ships:
		ids.append(ship.id)
	assert_eq(ids, [3, 4, 5] as Array[int])


func test_purchase_does_not_use_the_random_generator() -> void:
	var v: Voyage = _voyage()
	var before: Dictionary = v.get_state().rng.to_dict()
	_buy_now(v)
	assert_eq(v.get_state().rng.to_dict(), before)


func test_buyer_keeps_its_position_cargo_and_heading() -> void:
	var v: Voyage = _voyage()
	var buyer: Ship = v.get_state().get_ship(BUYER)
	buyer.cargo = ["wood"] as Array[String]
	buyer.heading = 1.25
	_buy_now(v)
	assert_eq(buyer.cell(), DOCK_1)
	assert_eq(buyer.cargo, ["wood"] as Array[String])
	assert_eq(buyer.heading, 1.25)
	assert_eq(v.get_state().ships_of(1)[1].heading, 1.25)


func test_purchase_with_more_than_the_price_keeps_the_rest() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_ship(BUYER).purse = 14
	_buy_now(v)
	assert_eq(v.get_state().get_ship(BUYER).purse, 4)


func test_second_purchase_gets_the_next_id_and_cell() -> void:
	var v: Voyage = _voyage()
	_buy_now(v)
	v.get_state().get_ship(BUYER).purse = 10
	var events: Array[GameEvent] = _buy_now(v)
	var evs: Array[GameEvent] = SimHelpers.of_type(events, ShipPurchase.EVENT_SHIP_BOUGHT)
	assert_eq(evs[0].data["ship_id"], 6)
	assert_eq(evs[0].data["cell"], [6, 8], "north is taken, so east")


# --- placement ---------------------------------------------------------------

func test_placement_skips_land_to_the_next_direction() -> void:
	# Rock at (5,6) touches the cells N, NE and NW of the dock, which the shore buffer closes.
	var v: Voyage = _voyage([Vector2i(5, 6)] as Array[Vector2i])
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1)[1].cell(), Vector2i(6, 8), "N is closed, so E")


## Rocks two tiles from the dock close the ring cells beside them (the shore
## buffer), so the first open cell in direction order moves round the ring.
func test_placement_follows_the_direction_order() -> void:
	var cases: Array = [
		[[Vector2i(5, 6)], Vector2i(6, 8)],
		[[Vector2i(5, 6), Vector2i(7, 8)], Vector2i(5, 9)],
		[[Vector2i(5, 6), Vector2i(7, 8), Vector2i(5, 10)], Vector2i(4, 8)],
		# N, E, S and W all closed: only the north-east diagonal is left.
		[[Vector2i(4, 6), Vector2i(7, 9), Vector2i(4, 10), Vector2i(3, 7)], Vector2i(6, 7)],
	]
	for i: int in cases.size():
		var land: Array[Vector2i] = []
		land.assign(cases[i][0])
		var v: Voyage = _voyage(land)
		_buy_now(v)
		assert_eq(v.get_state().ships_of(1)[1].cell(), cases[i][1], "case %d" % i)


func test_placement_skips_cells_occupied_by_ships() -> void:
	var v: Voyage = _voyage()
	var rival: Ship = v.get_state().get_ship(RIVAL_SHIP)
	rival.position = Vector2(5.9, 7.1)  # cell (5,7): any spot inside the cell counts
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1)[1].cell(), Vector2i(6, 8))


func test_placement_falls_back_to_the_dock_when_all_neighbours_are_blocked() -> void:
	var land: Array[Vector2i] = [Vector2i(5, 7), Vector2i(6, 8), Vector2i(5, 9), Vector2i(4, 8),
		Vector2i(6, 7), Vector2i(6, 9), Vector2i(4, 9)]
	var v: Voyage = _voyage(land)
	v.get_state().get_ship(RIVAL_SHIP).position = Vector2(4.5, 7.5)  # the last cell
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1)[1].cell(), DOCK_1)


func test_placement_at_the_map_edge_ignores_cells_off_the_map() -> void:
	var v: Voyage = _voyage()
	var d: Vector2i = Vector2i(5, 0)
	v.get_state().get_ship(BUYER).position = Vector2(d) + Vector2(0.5, 0.5)
	v.get_state().map.islands[0].dock = d
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1)[1].cell(), Vector2i(6, 0), "N is off the map, so E")


# --- rejections --------------------------------------------------------------

func test_moving_ship_cannot_buy() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_ship(BUYER).path = [Vector2i(6, 8)] as Array[Vector2i]
	_assert_rejected(v, "not_at_own_harbour")
	assert_eq(v.get_state().get_ship(BUYER).purse, 10)


func test_home_dock_is_not_a_harbour_to_buy_at() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_ship(BUYER).position = Vector2(HOME_1) + Vector2(0.5, 0.5)
	_assert_rejected(v, "not_at_own_harbour")


func test_rivals_island_is_not_a_place_to_buy() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_claim(1).owner = 2
	_assert_rejected(v, "not_at_own_harbour")


func test_unclaimed_island_is_not_a_place_to_buy() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_claim(1).owner = -1
	_assert_rejected(v, "not_at_own_harbour")


func test_open_sea_is_not_a_place_to_buy() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_ship(BUYER).position = Vector2(3.5, 3.5)
	_assert_rejected(v, "not_at_own_harbour")


func test_nine_gold_is_not_enough() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_ship(BUYER).purse = 9
	_assert_rejected(v, "not_enough_gold")
	assert_eq(v.get_state().get_ship(BUYER).purse, 9)


func test_a_full_fleet_cannot_buy() -> void:
	var v: Voyage = _voyage()
	SimHelpers.add_ship(v, 1, Vector2i(2, 2))
	SimHelpers.add_ship(v, 1, Vector2i(3, 2))
	_assert_rejected(v, "fleet_full")
	assert_eq(v.get_state().get_ship(BUYER).purse, 10)


func test_fleet_of_two_can_still_buy_a_third() -> void:
	var v: Voyage = _voyage()
	SimHelpers.add_ship(v, 1, Vector2i(2, 2))
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1).size(), 3)


func test_another_captains_ship_cannot_be_used_to_buy() -> void:
	var v: Voyage = _voyage()
	_assert_rejected(v, "not_your_ship", 2, BUYER)
	assert_eq(v.get_state().get_ship(BUYER).purse, 10)


func test_unknown_ship_is_not_your_ship() -> void:
	var v: Voyage = _voyage()
	_assert_rejected(v, "not_your_ship", 1, 99)


func test_not_at_harbour_wins_over_gold_and_fleet() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_claim(1).owner = 2
	v.get_state().get_ship(BUYER).purse = 0
	SimHelpers.add_ship(v, 1, Vector2i(2, 2))
	SimHelpers.add_ship(v, 1, Vector2i(3, 2))
	_assert_rejected(v, "not_at_own_harbour")


func test_not_enough_gold_wins_over_full_fleet() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_ship(BUYER).purse = 0
	SimHelpers.add_ship(v, 1, Vector2i(2, 2))
	SimHelpers.add_ship(v, 1, Vector2i(3, 2))
	_assert_rejected(v, "not_enough_gold")


# --- helpers for presentation ------------------------------------------------

func test_can_buy_reports_empty_or_the_reason() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	assert_eq(ShipPurchase.can_buy(s, BUYER), "")
	assert_eq(ShipPurchase.can_buy(s, RIVAL_SHIP), "not_at_own_harbour")
	assert_eq(ShipPurchase.can_buy(s, 99), "not_your_ship")
	s.get_ship(BUYER).purse = 9
	assert_eq(ShipPurchase.can_buy(s, BUYER), "not_enough_gold")
	s.get_ship(BUYER).purse = 10
	s.get_ship(BUYER).path = [Vector2i(6, 8)] as Array[Vector2i]
	assert_eq(ShipPurchase.can_buy(s, BUYER), "not_at_own_harbour")
	s.get_ship(BUYER).path.clear()
	SimHelpers.add_ship(v, 1, Vector2i(2, 2))
	SimHelpers.add_ship(v, 1, Vector2i(3, 2))
	assert_eq(ShipPurchase.can_buy(s, BUYER), "fleet_full")


func test_can_buy_does_not_change_the_state() -> void:
	var v: Voyage = _voyage()
	var before: String = StateHash.of(v.get_state().to_dict())
	ShipPurchase.can_buy(v.get_state(), BUYER)
	assert_eq(StateHash.of(v.get_state().to_dict()), before)


func test_at_own_harbour_ignores_gold_fleet_and_movement() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var buyer: Ship = s.get_ship(BUYER)
	assert_true(ShipPurchase.at_own_harbour(s, buyer))
	buyer.purse = 0
	buyer.path = [Vector2i(6, 8)] as Array[Vector2i]
	assert_true(ShipPurchase.at_own_harbour(s, buyer))
	assert_false(ShipPurchase.at_own_harbour(s, s.get_ship(RIVAL_SHIP)))
	buyer.position = Vector2(6.5, 8.5)
	assert_false(ShipPurchase.at_own_harbour(s, buyer))
	buyer.position = Vector2(DOCK_2) + Vector2(0.5, 0.5)
	assert_false(ShipPurchase.at_own_harbour(s, buyer), "island 2 is unclaimed")
	s.get_claim(2).owner = 1
	assert_true(ShipPurchase.at_own_harbour(s, buyer))
	buyer.path.clear()
	buyer.purse = 10
	var event: GameEvent = SimHelpers.of_type(_buy_now(v), ShipPurchase.EVENT_SHIP_BOUGHT)[0]
	assert_eq(event.data["island_id"], 2)


# --- the new ship in play ----------------------------------------------------

func test_new_ship_can_be_ordered_on_the_next_tick() -> void:
	var v: Voyage = _voyage()
	_buy_now(v)
	var new_id: int = v.get_state().ships_of(1)[1].id
	var sail := SailToCommand.new()
	sail.captain_id = 1
	sail.ship_id = new_id
	sail.tick = v.get_state().tick
	sail.target = Vector2i(5, 3)
	assert_true(v.submit(sail))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_reasons(events), [])
	assert_false(v.get_state().get_ship(new_id).path.is_empty())
	assert_true(v.get_state().get_ship(BUYER).path.is_empty(), "the buyer stays put")


func test_new_ship_cargo_and_purse_are_separate_from_the_buyers() -> void:
	var v: Voyage = _voyage()
	v.get_state().get_ship(BUYER).cargo = ["fish"] as Array[String]
	_buy_now(v)
	var bought: Ship = v.get_state().ships_of(1)[1]
	bought.cargo.append("wood")
	bought.purse = 3
	assert_eq(v.get_state().get_ship(BUYER).cargo, ["fish"] as Array[String])
	assert_eq(v.get_state().get_ship(BUYER).purse, 0)


## A claim action cannot be in progress on an island its captain owns (the
## claim system clears it at once), so the claim that continues is the order.
func test_buyers_claim_order_continues_through_a_purchase() -> void:
	var v: Voyage = _voyage()
	var buyer: Ship = v.get_state().get_ship(BUYER)
	buyer.order_kind = Ship.OrderKind.CLAIM
	buyer.order_island_id = 2
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1).size(), 2)
	assert_eq(buyer.order_kind, Ship.OrderKind.CLAIM)
	assert_eq(buyer.order_island_id, 2)


func test_buyers_salvage_continues_through_a_purchase() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 12),
		[HOME_1, HOME_2] as Array[Vector2i])
	m.set_kind(Vector2i(5, 9), TileKind.Kind.ROCK)
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(5, 9), ["wood"] as Array[String], 0, false, DOCK_1)] as Array[WreckSite]
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 10), DOCK_1)] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])
	var buyer: Ship = v.get_state().get_ship(BUYER)
	v.get_state().get_claim(1).owner = 1
	buyer.position = Vector2(DOCK_1) + Vector2(0.5, 0.5)
	buyer.purse = 10
	SimHelpers.order_work(v, buyer, "wreck", 1)
	SimHelpers.run_events(v, 5)
	assert_eq(buyer.action_kind, Ship.ActionKind.SALVAGE)
	assert_eq(buyer.action_progress_ticks, 5)
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1).size(), 2)
	assert_eq(buyer.action_kind, Ship.ActionKind.SALVAGE)
	assert_eq(buyer.action_progress_ticks, 6, "the work did not restart")


func test_buyers_sail_order_is_not_a_purchase_blocker_once_it_has_arrived() -> void:
	var v: Voyage = _voyage()
	var buyer: Ship = v.get_state().get_ship(BUYER)
	buyer.order_kind = Ship.OrderKind.SAIL  # stopped, order record only
	_buy_now(v)
	assert_eq(v.get_state().ships_of(1).size(), 2)
	assert_eq(buyer.order_kind, Ship.OrderKind.SAIL)


func test_new_ship_reveals_fog_on_the_purchase_tick() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var captain: Captain = s.get_captain(1)
	var width: int = s.map.width
	# Row 2 is five tiles above the new ship at (5,7) and six above the buyer.
	captain.fog[2 * width + 5] = 0
	SimHelpers.run_events(v, 1)
	assert_eq(captain.fog[2 * width + 5], 0, "the buyer alone cannot see row 2")
	v.submit(_buy(1, BUYER, s.tick))
	SimHelpers.run_events(v, 1)
	assert_eq(captain.fog[2 * width + 5], 1)


# --- serialisation, determinism, replay --------------------------------------

func test_state_with_a_bought_ship_round_trips_with_an_equal_hash() -> void:
	var v: Voyage = _voyage()
	_buy_now(v)
	var d: Dictionary = v.get_state().to_dict()
	var back: VoyageState = VoyageState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(back)
	assert_eq(back.ships_of(1).size(), 2)
	assert_eq(back.ships_of(1)[1].id, 5)
	assert_eq(back.ids.next_id(), 6)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(d))


func test_pending_buy_command_survives_a_snapshot() -> void:
	var v: Voyage = _voyage()
	v.submit(_buy(1, BUYER, 5))
	var back: VoyageState = VoyageState.from_dict(
		JSON.parse_string(JSON.stringify(v.get_state().to_dict())))
	assert_true(back.pending[0] is BuyShipCommand)
	assert_eq((back.pending[0] as BuyShipCommand).ship_id, BUYER)


func _two_captain_run() -> Array:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.get_claim(2).owner = 2
	var rival: Ship = s.get_ship(RIVAL_SHIP)
	rival.position = Vector2(DOCK_2) + Vector2(0.5, 0.5)
	rival.purse = 10
	# Captain 2's command is submitted first; the lower captain is still applied first.
	v.submit(_buy(2, RIVAL_SHIP, 3))
	v.submit(_buy(1, BUYER, 3))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 6)
	return [StateHash.of(s.to_dict()), SimHelpers.of_type(events, ShipPurchase.EVENT_SHIP_BOUGHT), s]


func test_two_captains_buying_on_one_tick_are_deterministic_and_lower_captain_first() -> void:
	var a: Array = _two_captain_run()
	var b: Array = _two_captain_run()
	assert_eq(a[0], b[0])
	var bought: Array = a[1]
	assert_eq(bought.size(), 2)
	assert_eq([bought[0].data["captain_id"], bought[1].data["captain_id"]], [1, 2])
	assert_eq([bought[0].data["ship_id"], bought[1].data["ship_id"]], [5, 6])
	assert_eq(bought[0].tick, 3)
	assert_eq(bought[1].tick, 3)


func test_replay_with_a_buy_command_reproduces_its_hash() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 12),
		[HOME_1, HOME_2] as Array[Vector2i])
	m.set_kind(Vector2i(5, 9), TileKind.Kind.ROCK)
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(5, 9), [] as Array[String], 10, false, DOCK_1)] as Array[WreckSite]
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 10), DOCK_1)] as Array[IslandSite]
	var claim := ClaimCommand.new()
	claim.captain_id = 1
	claim.ship_id = BUYER
	claim.island_id = 1
	var work := WorkSiteCommand.new()
	work.captain_id = 1
	work.ship_id = BUYER
	work.tick = 400  # once the claim is done
	work.site_kind = WorkSiteCommand.KIND_WRECK
	work.site_id = 1
	var commands: Array[Command] = [claim, work, _buy(1, BUYER, 700)]
	var replay: Replay = Replay.record(m.to_dict(), 5, 40.0, [SLOOP, SLOOP] as Array[int], commands)
	assert_not_null(replay)
	assert_eq(replay.verify(), "")
	var again: Replay = Replay.from_dict(JSON.parse_string(JSON.stringify(replay.to_dict())))
	assert_not_null(again)
	assert_true(again.run())
	assert_eq(again.final_hash, replay.expected_hash)
	# The purchase really happened: the same script on a live voyage ends with two ships.
	var v: Voyage = Voyage.create(Replay.build_map_from(replay.map_source), 5, 40.0,
		[SLOOP, SLOOP] as Array[int])
	for c: Command in commands:
		v.submit(c)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 800)
	assert_eq(SimHelpers.of_type(events, ShipPurchase.EVENT_SHIP_BOUGHT).size(), 1)
	assert_eq(v.get_state().ships_of(1).size(), 2)
	assert_eq(StateHash.of(v.get_state().to_dict()), replay.expected_hash)
