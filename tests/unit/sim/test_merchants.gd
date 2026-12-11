extends GutTest
## Merchants: spawning, port choice, trade, leaving, ports and dictionaries (spec M3 T4).

const SLOOP: int = ShipClass.Kind.SLOOP
const FAR_DUE: int = 100000


## 40x10 sea, home docks at (0,5) and (39,5) (captains 1 and 2), harbour island
## 1 with its dock at (20,5). No merchant is due unless a test says so.
func _voyage(seed_value: int = 1) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 10),
		[Vector2i(0, 5), Vector2i(39, 5)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(20, 4), Vector2i(20, 5))] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, seed_value, 200.0, [SLOOP, SLOOP] as Array[int])
	v.get_state().next_merchant_tick = FAR_DUE
	return v


func _claim_island(v: Voyage, captain_id: int) -> void:
	var s: VoyageState = v.get_state()
	s.claims[0].owner = captain_id
	s.claims[0].next_income_tick = FAR_DUE


## A merchant with `cargo_count` wood heading for the best port from `pos`.
func _add(v: Voyage, pos: Vector2, cargo_count: int = 6) -> Merchant:
	var s: VoyageState = v.get_state()
	var m := Merchant.new()
	m.id = s.next_merchant_id
	s.next_merchant_id += 1
	m.position = pos
	for i: int in cargo_count:
		m.cargo.append("wood")
	m.starting_cargo = cargo_count
	var choice: Dictionary = Ports.choose(s, NavGrid.new(s.map), pos)
	m.port_key = choice["port"].key
	m.path = choice["path"]
	s.merchants.append(m)
	return m


func _gold(v: Voyage, captain_id: int) -> int:
	return v.get_state().get_captain(captain_id).banked_gold


## M3-T18 mutation probe: the order of dropped items was unpinned (pop_back survived).
func test_a_hit_drops_the_first_two_cargo_items_in_order() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var m: Merchant = _add(v, Vector2(10.5, 5.5), 0)
	m.cargo = ["fish", "wood", "wood", "fish"] as Array[String]
	MerchantSystem.hit(s, NavGrid.new(s.map), m, 1, [] as Array[GameEvent])
	assert_eq(m.cargo, ["wood", "fish"] as Array[String], "the first two items left")
	var kinds: Array[String] = []
	for d: DroppedCrate in s.dropped:
		kinds.append(d.kind)
	assert_eq(kinds, ["fish", "wood"] as Array[String])


# --- spawn timing ---

func test_first_spawn_is_scheduled_at_create_within_jitter_of_200() -> void:
	for seed_value: int in [1, 2, 3, 4, 5, 6]:
		var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 10),
			[Vector2i(0, 5)] as Array[Vector2i])
		var v: Voyage = Voyage.create(m, seed_value, 100.0, [SLOOP] as Array[int])
		var due: int = v.get_state().next_merchant_tick
		assert_between(due, 100, 300)


func test_first_spawn_tick_uses_the_given_generator() -> void:
	var a := SeededRandom.new(9)
	var b := SeededRandom.new(9)
	assert_eq(MerchantSystem.first_spawn_tick(a), MerchantSystem.first_spawn_tick(b))
	assert_eq(a.get_state(), b.get_state())


func test_nothing_spawns_before_the_due_tick_and_one_spawns_on_it() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.next_merchant_tick = 10
	SimHelpers.step_n(v, 10)
	assert_eq(s.merchants.size(), 0)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(s.merchants.size(), 1)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_SPAWNED).size(), 1)
	assert_eq(s.merchants[0].id, 1)
	assert_eq(s.next_merchant_id, 2)


func test_next_spawn_is_400_plus_or_minus_100_ticks_later() -> void:
	for seed_value: int in [1, 2, 3, 4, 5, 6, 7, 8]:
		var v: Voyage = _voyage(seed_value)
		v.get_state().next_merchant_tick = 3
		SimHelpers.step_n(v, 4)
		assert_between(v.get_state().next_merchant_tick, 3 + 300, 3 + 500)


func test_spawned_cargo_is_eight_to_sixteen_wood_or_fish() -> void:
	for seed_value: int in range(1, 13):
		var v: Voyage = _voyage(seed_value)
		var s: VoyageState = v.get_state()
		s.next_merchant_tick = 0
		v.step()
		assert_eq(s.merchants.size(), 1)
		var m: Merchant = s.merchants[0]
		assert_between(m.cargo.size(), 8, 16)
		for item: String in m.cargo:
			assert_true(Cargo.KINDS.has(item))


func test_spawn_uses_exactly_an_edge_cell() -> void:
	var v: Voyage = _voyage(4)
	var s: VoyageState = v.get_state()
	s.next_merchant_tick = 0
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	var spawned: GameEvent = SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_SPAWNED)[0]
	var cell := Vector2i(int(spawned.data["cell"][0]), int(spawned.data["cell"][1]))
	assert_true(cell.x == 0 or cell.x == 39 or cell.y == 0 or cell.y == 9)
	assert_true(Passability.is_open(s.map, cell))


func test_cap_blocks_spawn_and_the_next_tick_resumes_when_room_frees() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	for i: int in SimConstants.MERCHANT_MAX_ALIVE:
		_add(v, Vector2(10.5, 2.5))
	s.next_merchant_tick = 2
	SimHelpers.step_n(v, 6)
	assert_eq(s.merchants.size(), SimConstants.MERCHANT_MAX_ALIVE)
	assert_eq(s.next_merchant_tick, 2, "still due while the cap blocks")
	s.merchants.remove_at(0)
	v.step()
	assert_eq(s.merchants.size(), SimConstants.MERCHANT_MAX_ALIVE)
	assert_gt(s.next_merchant_tick, 6)


func test_spawn_cells_only_include_cells_that_reach_a_port() -> void:
	# The left strip (x 0..2) is sealed off from both ports, so no merchant spawns there.
	var rows: Array[String] = SimHelpers.empty_sea(20, 6)
	for y: int in 6:
		rows[y] = "...#" + rows[y].substr(4)
	var m: SeaMap = SimHelpers.map(rows, [Vector2i(10, 3)] as Array[Vector2i])
	for seed_value: int in range(1, 9):
		var v: Voyage = Voyage.create(m, seed_value, 100.0, [SLOOP] as Array[int])
		v.get_state().next_merchant_tick = 0
		v.step()
		assert_eq(v.get_state().merchants.size(), 1)
		assert_gt(v.get_state().merchants[0].position.x, 3.0)


# --- ports and port choice ---

func test_ports_list_home_docks_and_claimed_islands_sorted_by_key() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var keys: Array[String] = []
	for p: Ports.Port in Ports.all(s):
		keys.append(p.key)
	assert_eq(keys, ["home:1", "home:2"] as Array[String])
	_claim_island(v, 2)
	var all: Array[Ports.Port] = Ports.all(s)
	assert_eq(all.size(), 3)
	assert_eq(all[2].key, "island:1")
	assert_eq(all[2].owner_id, 2)
	assert_eq(all[2].cell, Vector2i(20, 5))
	assert_false(all[2].is_home)
	assert_eq(all[0].cell, Vector2i(0, 5))
	assert_eq(Ports.dock_level(s, 1), 1)


func test_home_ports_start_at_safety_70_and_a_claim_resets_the_island_to_70() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	assert_eq(s.port_safety, {"home:1": 70, "home:2": 70})
	SimHelpers.step_n(v, 1)
	assert_false(s.port_safety.has("island:1"), "unclaimed islands are not ports")
	SimHelpers.put(v, 1, Vector2i(20, 5))
	v.submit(SimHelpers.claim(v, 1, 1, 1))
	SimHelpers.step_n(v, 70)
	assert_eq(s.claims[0].owner, 1)
	assert_eq(s.port_safety["island:1"], 70)
	s.port_safety["island:1"] = 12
	SimHelpers.put(v, 2, Vector2i(20, 5))
	v.submit(SimHelpers.claim(v, 2, s.tick, 1))
	SimHelpers.step_n(v, 70)
	assert_eq(s.claims[0].owner, 2)
	assert_eq(s.port_safety["island:1"], 70, "new owner resets the island")


func test_nearer_port_beats_the_safer_far_one() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.port_safety["home:2"] = 100
	var choice: Dictionary = Ports.choose(s, NavGrid.new(s.map), Vector2(3.5, 5.5))
	assert_eq(choice["port"].key, "home:1")


func test_safer_port_wins_when_distances_are_equal() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.port_safety["home:2"] = 90
	s.port_safety["home:1"] = 50
	# (20, 5) is 19.5 and 19.5 tiles from the two docks (centres 0.5 and 39.5).
	var choice: Dictionary = Ports.choose(s, NavGrid.new(s.map), Vector2(20.0, 5.5))
	assert_eq(choice["port"].key, "home:2")


func test_port_below_30_is_never_chosen_and_exactly_30_is() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var nav := NavGrid.new(s.map)
	s.port_safety["home:1"] = 29
	assert_eq(Ports.choose(s, nav, Vector2(1.5, 5.5))["port"].key, "home:2")
	s.port_safety["home:1"] = 30
	assert_eq(Ports.choose(s, nav, Vector2(1.5, 5.5))["port"].key, "home:1")


func test_tie_goes_to_the_lower_port_key() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var choice: Dictionary = Ports.choose(s, NavGrid.new(s.map), Vector2(20.0, 5.5))
	assert_eq(choice["port"].key, "home:1")


func test_no_eligible_port_gives_an_empty_choice() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.port_safety["home:1"] = 10
	s.port_safety["home:2"] = 29
	assert_true(Ports.choose(s, NavGrid.new(s.map), Vector2(20.5, 5.5)).is_empty())


func test_unreachable_port_is_skipped() -> void:
	var rows: Array[String] = SimHelpers.empty_sea(20, 3)
	for y: int in 3:
		rows[y] = rows[y].substr(0, 10) + "#" + rows[y].substr(11)
	var m: SeaMap = SimHelpers.map(rows, [Vector2i(0, 1), Vector2i(19, 1)] as Array[Vector2i])
	var v: Voyage = Voyage.create(m, 1, 50.0, [SLOOP, SLOOP] as Array[int])
	var s: VoyageState = v.get_state()
	var choice: Dictionary = Ports.choose(s, NavGrid.new(s.map), Vector2(12.5, 1.5))
	assert_eq(choice["port"].key, "home:2")


func test_route_follows_the_shared_nav_grid_and_never_crosses_land() -> void:
	var rows: Array[String] = SimHelpers.empty_sea(30, 9)
	for y: int in range(0, 7):
		rows[y] = rows[y].substr(0, 15) + "#" + rows[y].substr(16)
	var m: SeaMap = SimHelpers.map(rows, [Vector2i(0, 4), Vector2i(29, 4)] as Array[Vector2i])
	var v: Voyage = Voyage.create(m, 1, 50.0, [SLOOP, SLOOP] as Array[int])
	var s: VoyageState = v.get_state()
	var merchant: Merchant = _add(v, Vector2(29.5, 0.5))
	var nav := NavGrid.new(s.map)
	assert_eq(merchant.path, nav.find_path(Vector2i(29, 0), Vector2i(merchant.path.back())))
	for cell: Vector2i in merchant.path:
		assert_true(Passability.is_open(s.map, cell))


# --- movement and trade ---

func test_merchant_sails_at_2_5_tiles_per_second() -> void:
	var v: Voyage = _voyage()
	var merchant: Merchant = _add(v, Vector2(10.5, 5.5))
	assert_eq(merchant.port_key, "home:1")
	SimHelpers.step_n(v, 20)
	assert_almost_eq(merchant.position.x, 10.5 - 2.5, 0.001)
	assert_eq(merchant.mode, Merchant.Mode.SAILING)


func test_trade_at_a_home_port_pays_one_gold_per_cargo_and_banks_at_once() -> void:
	var v: Voyage = _voyage()
	var merchant: Merchant = _add(v, Vector2(3.5, 5.5), 6)
	var before: String = StateHash.of(v.get_state().to_dict())
	var arrived: bool = false
	var events: Array[GameEvent] = []
	for i: int in 100:
		v.step()
		events.append_array(v.drain_events())
		if merchant.mode == Merchant.Mode.TRADING and not arrived:
			arrived = true
			assert_eq(merchant.trade_ticks, 40)
			assert_eq(_gold(v, 1), 0)
		if not SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_TRADED).is_empty():
			break
	var traded: Array[GameEvent] = SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_TRADED)
	assert_true(arrived)
	assert_eq(traded.size(), 1)
	assert_eq(traded[0].data["payout"], 6)
	assert_eq(traded[0].data["captain_id"], 1)
	assert_eq(traded[0].data["port_key"], "home:1")
	assert_eq(traded[0].data["merchant_id"], merchant.id)
	assert_eq(_gold(v, 1), 6)
	assert_eq(_gold(v, 2), 0)
	assert_true(merchant.cargo.is_empty())
	assert_eq(merchant.mode, Merchant.Mode.LEAVING)
	assert_ne(StateHash.of(v.get_state().to_dict()), before)


func test_trade_takes_forty_ticks_docked() -> void:
	var v: Voyage = _voyage()
	var merchant: Merchant = _add(v, Vector2(0.5, 5.5), 5)
	v.step()
	assert_eq(merchant.mode, Merchant.Mode.TRADING)
	var traded_at: int = -1
	for i: int in 60:
		var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
		if not SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_TRADED).is_empty():
			traded_at = i + 1
			break
	assert_eq(traded_at, SimConstants.MERCHANT_TRADE_TICKS)


func test_trade_at_a_claimed_island_pays_half_rounded_down_to_the_owner() -> void:
	var v: Voyage = _voyage()
	_claim_island(v, 2)
	var merchant: Merchant = _add(v, Vector2(20.5, 5.5), 7)
	assert_eq(merchant.port_key, "island:1")
	SimHelpers.step_n(v, 60)
	assert_eq(_gold(v, 2), 3)
	assert_eq(_gold(v, 1), 0)


func test_merchant_leaves_to_the_nearest_edge_and_is_removed_with_an_event() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	_add(v, Vector2(0.5, 5.5), 4)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 80)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_TRADED).size(), 1)
	var left: Array[GameEvent] = SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_LEFT)
	assert_eq(left.size(), 1)
	assert_eq(s.merchants.size(), 0)


func test_leaving_merchant_cannot_be_targeted_state() -> void:
	var m := Merchant.new()
	for mode: int in [Merchant.Mode.FLEEING, Merchant.Mode.LEAVING]:
		m.mode = mode
		assert_true(m.is_untouchable())
	for mode: int in [Merchant.Mode.SAILING, Merchant.Mode.TRADING]:
		m.mode = mode
		assert_false(m.is_untouchable())


func test_refusal_when_safety_drops_below_30_between_spawn_and_arrival() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var merchant: Merchant = _add(v, Vector2(6.5, 5.5), 6)
	assert_eq(merchant.port_key, "home:1")
	s.port_safety["home:1"] = 29
	SimHelpers.step_n(v, 600)  # 6 tiles back to home:1, then 38 tiles to home:2, 2 s trade
	assert_eq(_gold(v, 1), 0, "refused port gets nothing")
	assert_eq(_gold(v, 2), 6, "merchant went to the other port")


func test_refusal_with_no_other_port_makes_the_merchant_leave_unpaid() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var merchant: Merchant = _add(v, Vector2(6.5, 5.5), 6)
	s.port_safety["home:1"] = 10
	s.port_safety["home:2"] = 10
	var events: Array[GameEvent] = SimHelpers.run_events(v, 60)
	assert_eq(_gold(v, 1) + _gold(v, 2), 0)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_TRADED).size(), 0)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_LEFT).size(), 1)
	assert_false(s.merchants.has(merchant))


func test_refusal_is_rechecked_only_on_arrival() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var merchant: Merchant = _add(v, Vector2(6.5, 5.5), 6)
	s.port_safety["home:1"] = 10
	v.step()
	assert_eq(merchant.port_key, "home:1", "still heading there en route")


func test_claimed_island_lost_mid_route_sends_the_merchant_to_another_port() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	_claim_island(v, 2)
	Ports.ensure_safety(s)
	var merchant: Merchant = _add(v, Vector2(25.5, 5.5), 6)
	assert_eq(merchant.port_key, "island:1")
	v.step()
	s.claims[0].owner = -1
	v.step()
	assert_ne(merchant.port_key, "island:1")
	assert_eq(merchant.mode, Merchant.Mode.SAILING)
	SimHelpers.step_n(v, 220)
	assert_eq(_gold(v, 2), 6, "home:2 is the nearest remaining port")


func test_port_vanishing_while_trading_makes_the_merchant_leave_unpaid() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	_claim_island(v, 2)
	Ports.ensure_safety(s)
	var merchant: Merchant = _add(v, Vector2(20.5, 5.5), 6)
	v.step()
	assert_eq(merchant.mode, Merchant.Mode.TRADING)
	s.claims[0].owner = -1
	v.step()
	assert_eq(merchant.mode, Merchant.Mode.LEAVING)
	assert_eq(merchant.cargo.size(), 6)
	assert_eq(_gold(v, 2), 0)


func test_island_captured_by_a_rival_while_trading_pays_the_new_owner_half() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	_claim_island(v, 2)
	Ports.ensure_safety(s)
	_add(v, Vector2(20.5, 5.5), 6)
	v.step()
	s.claims[0].owner = 1  # what a rival claim does; the port key survives
	SimHelpers.step_n(v, 45)
	assert_eq(_gold(v, 1), 3)
	assert_eq(_gold(v, 2), 0)


func test_merchant_spawns_leaving_and_unpaid_when_every_port_refuses() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.port_safety["home:1"] = 0
	s.port_safety["home:2"] = 0
	s.next_merchant_tick = 0
	# It spawns on an edge cell, which is already the nearest edge: it leaves at once.
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_SPAWNED).size(), 1)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_LEFT).size(), 1)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_TRADED).size(), 0)
	assert_eq(s.merchants.size(), 0)
	assert_eq(s.next_merchant_id, 2)
	assert_eq(_gold(v, 1) + _gold(v, 2), 0)


func test_merchants_use_their_own_ids_and_do_not_shift_ship_ids() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var next_id: int = s.ids.next_id()
	s.next_merchant_tick = 0
	SimHelpers.step_n(v, 3)
	assert_eq(s.merchants.size(), 1)
	assert_eq(s.ids.next_id(), next_id)


# --- dictionaries and determinism ---

func test_merchant_dict_round_trip() -> void:
	var m := Merchant.new()
	m.id = 3
	m.position = Vector2(4.5, 2.5)
	m.cargo = ["wood", "fish"] as Array[String]
	m.path = [Vector2i(4, 2), Vector2i(5, 2)] as Array[Vector2i]
	m.port_key = "home:1"
	m.hits = 2
	m.mode = Merchant.Mode.TRADING
	m.trade_ticks = 9
	m.raiders = [1, 4] as Array[int]
	var copy: Merchant = Merchant.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	assert_not_null(copy)
	assert_eq(StateHash.of(copy.to_dict()), StateHash.of(m.to_dict()))


func test_merchant_from_dict_rejects_malformed_fields() -> void:
	var good := Merchant.new()
	good.id = 1
	good.cargo = ["wood"] as Array[String]
	good.port_key = "home:1"
	var d: Dictionary = good.to_dict()
	assert_not_null(Merchant.from_dict(d))
	var cases: Array[Dictionary] = [
		{"id": 0}, {"hits": 4}, {"hits": -1}, {"mode": 4}, {"mode": -1}, {"trade_ticks": -1},
		{"cargo": ["gold"]}, {"cargo": "wood"}, {"role": 2}, {"role": -1}, {"starting_cargo": -1},
		{"starting_cargo": 17},
		{"cargo": ["wood", "wood", "wood", "wood", "wood", "wood", "wood", "wood",
			"wood", "wood", "wood", "wood", "wood", "wood", "wood", "wood", "wood"]},
		{"position": [1]}, {"position": "x"}, {"path": [[1]]}, {"port_key": 3},
		{"raiders": [2, 1]}, {"raiders": [1, 1]}, {"raiders": ["a"]}, {"raiders": null},
	]
	for patch: Dictionary in cases:
		var bad: Dictionary = d.duplicate(true)
		bad.merge(patch, true)
		assert_null(Merchant.from_dict(bad), str(patch))
	for key: String in d.keys():
		var missing: Dictionary = d.duplicate(true)
		missing.erase(key)
		assert_null(Merchant.from_dict(missing), "missing %s" % key)


func test_state_round_trip_keeps_merchants_counter_due_tick_and_safety() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	_add(v, Vector2(10.5, 5.5))
	s.next_merchant_tick = 321
	s.port_safety["home:2"] = 55
	var copy: VoyageState = VoyageState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_not_null(copy)
	assert_eq(StateHash.of(copy.to_dict()), StateHash.of(s.to_dict()))
	assert_eq(copy.merchants.size(), 1)
	assert_eq(copy.next_merchant_id, 2)
	assert_eq(copy.next_merchant_tick, 321)
	assert_eq(copy.port_safety["home:2"], 55)


func test_state_from_dict_rejects_bad_merchant_and_port_safety_data() -> void:
	var v: Voyage = _voyage()
	_add(v, Vector2(10.5, 5.5))
	var good: Dictionary = v.get_state().to_dict()
	assert_not_null(VoyageState.from_dict(good))
	for key: String in ["merchants", "next_merchant_id", "next_merchant_tick", "port_safety"]:
		var missing: Dictionary = good.duplicate(true)
		missing.erase(key)
		assert_null(VoyageState.from_dict(missing), "missing %s" % key)
	var cases: Array[Dictionary] = [
		{"next_merchant_id": 1},  # merchant id 1 is not below the counter
		{"next_merchant_id": 0},
		{"next_merchant_tick": -1},
		{"port_safety": {"home:1": 101}},
		{"port_safety": {"home:1": -1}},
		{"port_safety": {"home:1": 70.5}},
		{"port_safety": {"home:1": "70"}},
		{"port_safety": {"home:9": 70}},  # no such captain
		{"port_safety": {"island:7": 70}},  # no such island
		{"port_safety": {"dock:1": 70}},
		{"port_safety": {"home:01": 70}},
	]
	for patch: Dictionary in cases:
		var bad: Dictionary = good.duplicate(true)
		bad.merge(patch, true)
		assert_null(VoyageState.from_dict(bad), str(patch))
	var off_map: Dictionary = good.duplicate(true)
	off_map["merchants"][0]["position"] = [99.5, 0.5]
	assert_null(VoyageState.from_dict(off_map))
	var path_off: Dictionary = good.duplicate(true)
	path_off["merchants"][0]["path"] = [[99, 0]]
	assert_null(VoyageState.from_dict(path_off))


func test_port_safety_may_keep_an_entry_for_a_port_that_is_lost() -> void:
	var v: Voyage = _voyage()
	var d: Dictionary = v.get_state().to_dict()
	d["port_safety"]["island:1"] = 40
	var s: VoyageState = VoyageState.from_dict(d)
	assert_not_null(s)
	assert_eq(s.port_safety["island:1"], 40)


func test_merchant_voyages_are_deterministic_and_trade_for_somebody() -> void:
	var hashes: Array[String] = []
	var gold: Array[int] = []
	for run: int in 2:
		var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 10),
			[Vector2i(0, 5), Vector2i(39, 5)] as Array[Vector2i])
		var v: Voyage = Voyage.create(m, 7, 120.0, [SLOOP, SLOOP] as Array[int])
		v.run_until_end()
		hashes.append(StateHash.of(v.get_state().to_dict()))
		gold.append(_gold(v, 1) + _gold(v, 2))
		assert_false(StateHash.has_unsupported(v.get_state().to_dict()))
	assert_eq(hashes[0], hashes[1])
	assert_gt(gold[0], 0)
