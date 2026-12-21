extends GutTest
## Several ships per captain: ids, lookups, snapshots, orders, fog and the
## "lower ship id wins" tie rules. Buying is not built yet, so extra ships are
## added with SimHelpers.add_ship.

const SLOOP: int = ShipClass.Kind.SLOOP
const HOME_1: Vector2i = Vector2i(0, 1)
const HOME_2: Vector2i = Vector2i(11, 1)


## 12x3 sea, captains 1 and 2 (ships 3 and 4).
func _voyage() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[HOME_1, HOME_2] as Array[Vector2i])
	return Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])


func _order(cmd: ShipCommand, v: Voyage, captain_id: int, ship_id: int, tick: int) -> ShipCommand:
	cmd.captain_id = captain_id
	cmd.ship_id = ship_id
	cmd.tick = tick
	return cmd


func _sail(v: Voyage, captain_id: int, ship_id: int, tick: int, target: Vector2i) -> SailToCommand:
	var c := SailToCommand.new()
	c.target = target
	_order(c, v, captain_id, ship_id, tick)
	return c


func _rejections(events: Array[GameEvent]) -> Array[GameEvent]:
	return SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED)


# --- ids and lookups -------------------------------------------------------

func test_ship_ids_follow_all_captain_ids_in_slot_order() -> void:
	var s: VoyageState = _voyage().get_state()
	assert_eq([s.captains[0].id, s.captains[1].id], [1, 2] as Array[int])
	assert_eq([s.ships[0].id, s.ships[1].id], [3, 4] as Array[int])
	assert_eq([s.ships[0].captain_id, s.ships[1].captain_id], [1, 2] as Array[int])
	assert_eq(s.ids.next_id(), 5)


func test_added_ships_allocate_from_the_same_ids() -> void:
	var v: Voyage = _voyage()
	var extra: Ship = SimHelpers.add_ship(v, 1, Vector2i(3, 1))
	assert_eq(extra.id, 5)


func test_get_ship_finds_by_ship_id_not_captain_id() -> void:
	var s: VoyageState = _voyage().get_state()
	assert_eq(s.get_ship(3), s.ships[0])
	assert_eq(s.get_ship(4), s.ships[1])
	assert_null(s.get_ship(1), "1 is a captain id")
	assert_null(s.get_ship(99))


func test_ships_of_lists_one_captains_ships_sorted_by_id() -> void:
	var v: Voyage = _voyage()
	var a: Ship = SimHelpers.add_ship(v, 1, Vector2i(3, 1))
	var b: Ship = SimHelpers.add_ship(v, 2, Vector2i(4, 1))
	var c: Ship = SimHelpers.add_ship(v, 1, Vector2i(5, 1))
	var s: VoyageState = v.get_state()
	assert_eq(s.ships_of(1), [s.get_ship(3), a, c] as Array[Ship])
	assert_eq(s.ships_of(2), [s.get_ship(4), b] as Array[Ship])
	assert_eq(s.ships_of(99).size(), 0)


func test_first_ship_of_is_the_lowest_id_or_null() -> void:
	var v: Voyage = _voyage()
	SimHelpers.add_ship(v, 1, Vector2i(3, 1))
	var s: VoyageState = v.get_state()
	assert_eq(s.first_ship_of(1).id, 3)
	assert_eq(s.first_ship_of(2).id, 4)
	assert_null(s.first_ship_of(99))


func test_state_ships_stay_sorted_by_ship_id() -> void:
	var v: Voyage = _voyage()
	SimHelpers.add_ship(v, 1, Vector2i(3, 1))
	SimHelpers.add_ship(v, 2, Vector2i(4, 1))
	var ids: Array[int] = []
	for ship: Ship in v.get_state().ships:
		ids.append(ship.id)
	assert_eq(ids, [3, 4, 5, 6] as Array[int])


func test_fleet_rules_constants() -> void:
	assert_eq(FleetRules.MAX_SHIPS, 3)
	assert_eq(FleetRules.SHIP_PRICE, 10)
	assert_eq(FleetRules.BUYABLE_CLASS, ShipClass.Kind.SLOOP)


func test_ship_prices_per_class_and_unknown_kinds() -> void:
	assert_eq(FleetRules.price(ShipClass.Kind.SLOOP), 10)
	assert_eq(FleetRules.price(ShipClass.Kind.BRIGANTINE), 25)
	assert_eq(FleetRules.price(ShipClass.Kind.GALLEON), 45)
	assert_eq(FleetRules.price(-1), -1)
	assert_eq(FleetRules.price(3), -1)


# --- snapshots ---------------------------------------------------------------

func _through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d)) as Dictionary


func test_state_with_two_ships_for_one_captain_round_trips() -> void:
	var v: Voyage = _voyage()
	SimHelpers.add_ship(v, 1, Vector2i(3, 1)).purse = 6
	var d: Dictionary = v.get_state().to_dict()
	var back: VoyageState = VoyageState.from_dict(_through_json(d))
	assert_not_null(back)
	assert_eq(back.ships.size(), 3)
	assert_eq(back.ships_of(1).size(), 2)
	assert_eq(back.ships[2].id, 5)
	assert_eq(back.ships[2].purse, 6)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(d))


func test_ship_dict_carries_its_id() -> void:
	var s: Ship = _voyage().get_state().ships[1]
	assert_eq(s.to_dict()["id"], 4)
	assert_eq(Ship.from_dict(s.to_dict()).id, 4)
	var d: Dictionary = s.to_dict()
	d.erase("id")
	assert_null(Ship.from_dict(d))


func _loaded_with(v: Voyage, edit: Callable) -> VoyageState:
	var d: Dictionary = _through_json(v.get_state().to_dict())
	edit.call(d)
	return VoyageState.from_dict(d)


func test_from_dict_rejects_ship_ids_not_strictly_increasing() -> void:
	var v: Voyage = _voyage()
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["ships"][1]["id"] = d["ships"][0]["id"]))
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["ships"].reverse()))


func test_from_dict_rejects_a_ship_of_an_unknown_captain() -> void:
	var v: Voyage = _voyage()
	SimHelpers.add_ship(v, 2, Vector2i(10, 1))
	assert_not_null(VoyageState.from_dict(v.get_state().to_dict()))
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["ships"][2]["captain_id"] = 77), "captains 1 and 2 still have ships")


func test_from_dict_rejects_ids_of_zero_or_below() -> void:
	var v: Voyage = _voyage()
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["ships"][0]["id"] = 0))
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["ships"][0]["id"] = -2))
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["captains"][0]["id"] = 0
		d["ships"][0]["captain_id"] = 0))


func test_from_dict_rejects_a_ship_id_that_is_also_a_captain_id() -> void:
	assert_null(_loaded_with(_voyage(), func(d: Dictionary) -> void:
		d["ships"][1]["id"] = 2))


func test_from_dict_rejects_a_captain_with_no_ship() -> void:
	assert_null(_loaded_with(_voyage(), func(d: Dictionary) -> void:
		d["ships"].remove_at(1)))
	assert_null(_loaded_with(_voyage(), func(d: Dictionary) -> void:
		d["ships"][1]["captain_id"] = 1))


func test_from_dict_rejects_more_than_max_ships_and_accepts_exactly_max() -> void:
	var v: Voyage = _voyage()
	SimHelpers.add_ship(v, 1, Vector2i(3, 1))
	SimHelpers.add_ship(v, 1, Vector2i(4, 1))
	assert_eq(v.get_state().ships_of(1).size(), FleetRules.MAX_SHIPS)
	assert_not_null(VoyageState.from_dict(v.get_state().to_dict()))
	SimHelpers.add_ship(v, 1, Vector2i(5, 1))
	assert_null(VoyageState.from_dict(v.get_state().to_dict()))


func test_from_dict_rejects_ids_at_or_above_next_id() -> void:
	var v: Voyage = _voyage()
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["ids"]["next_id"] = 4), "ship id 4 is not below next_id 4")
	assert_not_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["ids"]["next_id"] = 5))
	assert_null(_loaded_with(v, func(d: Dictionary) -> void:
		d["captains"][1]["id"] = 5
		d["ships"][1]["captain_id"] = 5), "captain id above next_id")


func test_from_dict_rejects_captains_not_strictly_increasing() -> void:
	assert_null(_loaded_with(_voyage(), func(d: Dictionary) -> void:
		d["captains"].reverse()))


# --- orders ------------------------------------------------------------------

func test_order_for_a_rivals_ship_is_rejected_and_changes_nothing() -> void:
	var v: Voyage = _voyage()
	assert_true(v.submit(_sail(v, 1, 4, 0, Vector2i(5, 1))))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	var rejected: Array[GameEvent] = _rejections(events)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], "not_your_ship")
	assert_eq(rejected[0].data["ship_id"], 4)
	assert_eq(rejected[0].data["captain_id"], 1)
	assert_true(v.get_state().get_ship(4).is_stopped())
	assert_true(v.get_state().get_ship(3).is_stopped())


func test_order_for_an_unknown_ship_is_rejected() -> void:
	var v: Voyage = _voyage()
	for bad_id: int in [0, 1, 99, -1]:
		v.submit(_sail(v, 1, bad_id, v.get_state().tick, Vector2i(5, 1)))
	var rejected: Array[GameEvent] = _rejections(SimHelpers.run_events(v, 1))
	assert_eq(rejected.size(), 4)
	for e: GameEvent in rejected:
		assert_eq(e.data["reason"], "not_your_ship")


func test_claim_and_cancel_for_a_rivals_ship_are_rejected_with_ship_id() -> void:
	var v: Voyage = _voyage()
	var claim := ClaimCommand.new()
	claim.island_id = 1
	v.submit(_order(claim, v, 1, 4, 0))
	v.submit(_order(CancelCommand.new(), v, 1, 4, 0))
	var rejected: Array[GameEvent] = _rejections(SimHelpers.run_events(v, 1))
	assert_eq(rejected.size(), 2)
	assert_eq([rejected[0].data["command"], rejected[1].data["command"]],
		["claim", "cancel"])
	assert_eq(rejected[1].data["ship_id"], 4)


func test_rejected_order_for_own_ship_carries_its_ship_id() -> void:
	var v: Voyage = _voyage()
	v.submit(_sail(v, 1, 3, 0, Vector2i(5, 50)))
	var rejected: Array[GameEvent] = _rejections(SimHelpers.run_events(v, 1))
	assert_eq(rejected[0].data["reason"], "unreachable")
	assert_eq(rejected[0].data["ship_id"], 3)


func test_two_ships_of_one_captain_move_independently() -> void:
	var v: Voyage = _voyage()
	var second: Ship = SimHelpers.add_ship(v, 1, Vector2i(0, 2))
	var first: Ship = v.get_state().get_ship(3)
	first.heading = 0.0
	second.heading = 0.0
	v.submit(_sail(v, 1, 3, 0, Vector2i(8, 1)))
	v.submit(_sail(v, 1, second.id, 0, Vector2i(3, 2)))
	SimHelpers.step_n(v, 200)
	assert_eq(first.cell(), Vector2i(8, 1))
	assert_eq(second.cell(), Vector2i(3, 2))
	assert_eq(v.get_state().get_ship(4).position, Vector2(11.5, 1.5), "rival untouched")


func test_a_new_order_for_one_ship_leaves_the_other_ships_route() -> void:
	var v: Voyage = _voyage()
	var second: Ship = SimHelpers.add_ship(v, 1, Vector2i(0, 2))
	v.submit(_sail(v, 1, 3, 0, Vector2i(9, 1)))
	v.submit(_sail(v, 1, second.id, 0, Vector2i(9, 2)))
	SimHelpers.step_n(v, 10)
	var route: Array[Vector2i] = second.path.duplicate()
	v.submit(_sail(v, 1, 3, v.get_state().tick, Vector2i(2, 1)))
	v.step()
	var first: Ship = v.get_state().get_ship(3)
	assert_eq(first.path[first.path.size() - 1], Vector2i(2, 1))
	assert_eq(second.path[second.path.size() - 1], Vector2i(9, 2))
	assert_lte(second.path.size(), route.size(), "same route, not restarted")


func test_cancel_affects_only_its_own_ship() -> void:
	var v: Voyage = _voyage()
	var second: Ship = SimHelpers.add_ship(v, 1, Vector2i(0, 2))
	v.submit(_sail(v, 1, 3, 0, Vector2i(9, 1)))
	v.submit(_sail(v, 1, second.id, 0, Vector2i(9, 2)))
	SimHelpers.step_n(v, 10)
	v.submit(_order(CancelCommand.new(), v, 1, 3, v.get_state().tick))
	v.step()
	assert_true(v.get_state().get_ship(3).is_stopped())
	assert_eq(v.get_state().get_ship(3).order_kind, Ship.OrderKind.NONE)
	assert_false(second.is_stopped())
	assert_eq(second.order_kind, Ship.OrderKind.SAIL)


# --- fog and visibility ----------------------------------------------------------

func _wide_voyage() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 3),
		[Vector2i(0, 1), Vector2i(39, 1)] as Array[Vector2i])
	return Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])


func test_a_second_ship_reveals_fog_for_its_captain() -> void:
	var v: Voyage = _wide_voyage()
	var s: VoyageState = v.get_state()
	assert_false(Visibility.is_revealed(s, 1, Vector2i(20, 1)))
	SimHelpers.add_ship(v, 1, Vector2i(20, 1))
	v.step()
	assert_true(Visibility.is_revealed(s, 1, Vector2i(20, 1)))
	assert_true(Visibility.is_revealed(s, 1, Vector2i(25, 1)))
	assert_false(Visibility.is_revealed(s, 2, Vector2i(20, 1)), "rival fog unchanged")


func test_can_see_works_through_any_of_the_viewers_ships() -> void:
	var v: Voyage = _wide_voyage()
	var s: VoyageState = v.get_state()
	var far := Vector2(20.5, 1.5)
	assert_false(Visibility.can_see(s, 1, far))
	SimHelpers.add_ship(v, 1, Vector2i(20, 1))
	assert_true(Visibility.can_see(s, 1, far))
	assert_false(Visibility.can_see(s, 99, far))


func test_visible_ships_has_all_own_ships_and_rivals_seen_by_any_of_them() -> void:
	var v: Voyage = _wide_voyage()
	var s: VoyageState = v.get_state()
	var far_own: Ship = SimHelpers.add_ship(v, 1, Vector2i(35, 1))
	var ids: Array[int] = []
	for ship: Ship in Visibility.visible_ships(s, 1):
		ids.append(ship.id)
	assert_eq(ids, [3, 4, far_own.id] as Array[int], "rival at 39 seen by the ship at 35")
	ids.clear()
	for ship: Ship in Visibility.visible_ships(s, 2):
		ids.append(ship.id)
	assert_eq(ids, [4, far_own.id] as Array[int], "rival sees the far ship, not ship 3")
	far_own.position = Vector2(20.5, 1.5)
	ids.clear()
	for ship: Ship in Visibility.visible_ships(s, 1):
		ids.append(ship.id)
	assert_eq(ids, [3, far_own.id] as Array[int], "own ships always listed, unseen rival not")


# --- ties and banking --------------------------------------------------------------

func test_contested_crate_goes_to_the_lower_ship_id() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var crate := Crate.new()
	crate.id = 0
	crate.tile = Vector2i(5, 1)
	crate.landing = crate.tile
	crate.kind = "fish"
	s.crates.append(crate)
	var late: Ship = SimHelpers.add_ship(v, 1, Vector2i(5, 1))
	SimHelpers.put(v, 2, Vector2i(5, 1))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	var got: Array[GameEvent] = SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED)
	assert_eq(got.size(), 1)
	assert_eq(got[0].data["ship_id"], 4, "ship 4 (captain 2) is lower than ship 5")
	assert_eq(got[0].data["captain_id"], 2)
	assert_eq(s.get_ship(4).cargo.size(), 1)
	assert_eq(late.cargo.size(), 0)


func test_both_ships_of_a_captain_bank_at_home_and_credit_the_captain() -> void:
	var v: Voyage = _voyage()
	var first: Ship = v.get_state().get_ship(3)
	var second: Ship = SimHelpers.add_ship(v, 1, HOME_1)
	first.cargo = ["wood"] as Array[String]
	second.cargo = ["fish"] as Array[String]
	second.purse = 5
	var events: Array[GameEvent] = SimHelpers.run_events(v, 40)
	var c: Captain = v.get_state().get_captain(1)
	assert_eq([c.banked_wood, c.banked_fish, c.banked_gold], [1, 1, 5])
	assert_true(first.cargo.is_empty())
	assert_true(second.cargo.is_empty())
	assert_eq(second.purse, 0)
	var banked: Array[GameEvent] = SimHelpers.of_type(events, BankingSystem.EVENT_ITEM_BANKED)
	var by_ship: Dictionary = {}
	for e: GameEvent in banked:
		assert_eq(e.data["captain_id"], 1)
		by_ship[e.data["ship_id"]] = int(by_ship.get(e.data["ship_id"], 0)) + 1
	assert_eq(by_ship, {3: 1, second.id: 2})
	var done: Array[GameEvent] = SimHelpers.of_type(events, BankingSystem.EVENT_BANKING_DONE)
	var done_ships: Array[int] = []
	for e: GameEvent in done:
		done_ships.append(e.data["ship_id"])
	assert_eq(done_ships, [3, second.id] as Array[int])


func test_ship_arrived_event_carries_ship_and_captain() -> void:
	var v: Voyage = _voyage()
	var second: Ship = SimHelpers.add_ship(v, 1, Vector2i(0, 2))
	v.submit(_sail(v, 1, second.id, 0, Vector2i(2, 2)))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 100)
	var arrived: Array[GameEvent] = SimHelpers.of_type(events, MovementSystem.EVENT_SHIP_ARRIVED)
	assert_eq(arrived.size(), 1)
	assert_eq(arrived[0].data["ship_id"], second.id)
	assert_eq(arrived[0].data["captain_id"], 1)


func test_salvage_dig_and_claim_events_carry_ship_id() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[HOME_1, HOME_2] as Array[Vector2i])
	m.set_kind(Vector2i(6, 0), TileKind.Kind.GRASS)
	m.islands = [SimHelpers.harbour(1, Vector2i(6, 0), Vector2i(6, 1))] as Array[IslandSite]
	var wreck := WreckSite.new()
	wreck.id = 1
	wreck.tile = Vector2i(3, 1)
	wreck.landing = wreck.tile
	wreck.gold = 4
	wreck.boat_tiles = 0
	m.wrecks = [wreck] as Array[WreckSite]
	var spot := TreasureSite.new()
	spot.id = 2
	spot.tile = Vector2i(9, 0)
	spot.access = Vector2i(9, 1)
	spot.boat_tiles = 0
	m.treasure_spots = [spot] as Array[TreasureSite]
	var v: Voyage = Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])
	var diver: Ship = SimHelpers.add_ship(v, 1, Vector2i(3, 1))
	var digger: Ship = SimHelpers.add_ship(v, 1, Vector2i(9, 1))
	v.get_state().get_captain(1).known_treasure.append(2)
	var claimer: Ship = SimHelpers.add_ship(v, 1, Vector2i(6, 1))
	claimer.order_kind = Ship.OrderKind.CLAIM
	claimer.order_island_id = 1
	SimHelpers.order_work(v, diver, "wreck", 1)
	SimHelpers.order_work(v, digger, "treasure", 2)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 70)
	var salvaged: Array[GameEvent] = SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED)
	var dug: Array[GameEvent] = SimHelpers.of_type(events, SalvageSystem.EVENT_TREASURE_DUG)
	var claimed: Array[GameEvent] = SimHelpers.of_type(events, ClaimSystem.EVENT_ISLAND_CLAIMED)
	assert_eq(salvaged.size(), 1)
	assert_eq(salvaged[0].data["ship_id"], diver.id)
	assert_eq(dug.size(), 1)
	assert_eq(dug[0].data["ship_id"], digger.id)
	assert_eq(claimed.size(), 1)
	assert_eq(claimed[0].data["ship_id"], claimer.id)
	assert_eq(claimed[0].data["captain_id"], 1)


func test_two_ships_per_captain_voyage_is_deterministic() -> void:
	var hashes: Array[String] = []
	for i: int in 2:
		var v: Voyage = _voyage()
		var second: Ship = SimHelpers.add_ship(v, 1, Vector2i(0, 2))
		var rival_second: Ship = SimHelpers.add_ship(v, 2, Vector2i(11, 2))
		v.submit(_sail(v, 1, 3, 0, Vector2i(8, 1)))
		v.submit(_sail(v, 1, second.id, 3, Vector2i(5, 2)))
		v.submit(_sail(v, 2, rival_second.id, 0, Vector2i(2, 2)))
		v.submit(_sail(v, 2, 4, 50, Vector2i(1, 1)))
		v.submit(_order(CancelCommand.new(), v, 1, second.id, 90))
		v.run_until_end()
		hashes.append(StateHash.of(v.get_state().to_dict()))
	assert_eq(hashes[0], hashes[1])
	assert_ne(hashes[0], "")
