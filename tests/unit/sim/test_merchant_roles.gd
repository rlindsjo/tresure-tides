extends GutTest
## Merchant roles (trader or passer) and the drench bounty (spec M3 T13a).

const SLOOP: int = ShipClass.Kind.SLOOP
const FAR_DUE: int = 100000


func _voyage(seed_value: int = 1) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 10),
		[Vector2i(0, 5), Vector2i(39, 5)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(20, 4), Vector2i(20, 5))] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, seed_value, 200.0, [SLOOP, SLOOP] as Array[int])
	v.get_state().next_merchant_tick = FAR_DUE
	return v


func _add(v: Voyage, pos: Vector2, cargo_count: int, role: int = Merchant.Role.TRADER) -> Merchant:
	var s: VoyageState = v.get_state()
	var m := Merchant.new()
	m.id = s.next_merchant_id
	s.next_merchant_id += 1
	m.position = pos
	m.role = role
	for i: int in cargo_count:
		m.cargo.append("wood")
	m.starting_cargo = cargo_count
	s.merchants.append(m)
	return m


func _spawn_one(seed_value: int) -> Merchant:
	var v: Voyage = _voyage(seed_value)
	var s: VoyageState = v.get_state()
	s.next_merchant_tick = 0
	v.step()
	return s.merchants[0]


func _drench(v: Voyage, m: Merchant, captain_id: int) -> Array[GameEvent]:
	var s: VoyageState = v.get_state()
	var events: Array[GameEvent] = []
	for i: int in SimConstants.MERCHANT_MAX_HITS:
		MerchantSystem.hit(s, NavGrid.new(s.map), m, captain_id, events)
	return events


func test_spawned_merchants_roll_both_roles_and_remember_their_starting_cargo() -> void:
	var passers: int = 0
	var traders: int = 0
	for seed_value: int in range(1, 61):
		var m: Merchant = _spawn_one(seed_value)
		assert_eq(m.starting_cargo, m.cargo.size())
		if m.role == Merchant.Role.PASSER:
			passers += 1
		else:
			traders += 1
	assert_between(passers, 12, 36, "about 40% passers")
	assert_gt(traders, passers, "traders are the majority")


func test_a_passer_has_no_port_and_a_dotted_route_to_a_far_edge() -> void:
	var found: int = 0
	for seed_value: int in range(1, 41):
		var m: Merchant = _spawn_one(seed_value)
		if m.role != Merchant.Role.PASSER:
			continue
		found += 1
		assert_eq(m.port_key, "")
		assert_eq(m.mode, Merchant.Mode.SAILING)
		assert_false(m.path.is_empty())
		var end: Vector2i = m.path[m.path.size() - 1]
		assert_true(end.x == 0 or end.x == 39 or end.y == 0 or end.y == 9)
		assert_false(m.is_untouchable(), "a passer can be raided")
		assert_gt(Vector2(end).distance_to(m.position), 15.0, "a far edge")
	assert_gt(found, 0)


func test_a_passer_leaves_at_its_edge_unpaid_and_keeps_its_cargo() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var m: Merchant = _add(v, Vector2(35.5, 5.5), 10, Merchant.Role.PASSER)
	m.path = [Vector2i(36, 5), Vector2i(39, 5)] as Array[Vector2i]
	var gold: int = s.get_captain(1).banked_gold + s.get_captain(2).banked_gold
	var events: Array[GameEvent] = SimHelpers.run_events(v, 100)
	assert_eq(s.merchants.size(), 0)
	var left: Array[GameEvent] = SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_LEFT)
	assert_eq(left.size(), 1)
	assert_eq(left[0].data["cargo"], 10)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_TRADED).size(), 0)
	assert_eq(s.get_captain(1).banked_gold + s.get_captain(2).banked_gold, gold)


func test_drenching_pays_half_the_starting_cargo_at_once_to_the_third_hitter() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var m: Merchant = _add(v, Vector2(10.5, 2.5), 12)
	var events: Array[GameEvent] = []
	var nav := NavGrid.new(s.map)
	MerchantSystem.hit(s, nav, m, 1, events)
	MerchantSystem.hit(s, nav, m, 1, events)
	assert_eq(s.get_captain(2).banked_gold, 0)
	assert_eq(s.get_captain(1).banked_gold, 0, "no bounty before the third hit")
	MerchantSystem.hit(s, nav, m, 2, events)
	assert_eq(s.get_captain(2).banked_gold, 6, "12 cargo at the start, 50%")
	assert_eq(s.get_captain(1).banked_gold, 0)
	var drenched: Array[GameEvent] = SimHelpers.of_type(events,
		MerchantSystem.EVENT_MERCHANT_DRENCHED)
	assert_eq(drenched.size(), 1)
	assert_eq(drenched[0].data["bounty"], 6)
	assert_eq(drenched[0].data["captain_id"], 2)


func test_bounty_ignores_cargo_already_dropped_and_rounds_down() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, Vector2(10.5, 2.5), 9)
	_drench(v, m, 1)
	assert_eq(v.get_state().get_captain(1).banked_gold, 4, "floor(9 / 2)")


func test_a_merchant_with_no_starting_cargo_pays_no_bounty() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, Vector2(10.5, 2.5), 0)
	_drench(v, m, 1)
	assert_eq(v.get_state().get_captain(1).banked_gold, 0)


func test_a_fleeing_merchant_cannot_be_drenched_again_for_a_second_bounty() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var m: Merchant = _add(v, Vector2(10.5, 2.5), 10)
	_drench(v, m, 1)
	assert_eq(s.get_captain(1).banked_gold, 5)
	var events: Array[GameEvent] = _drench(v, m, 2)
	assert_eq(s.get_captain(2).banked_gold, 0)
	assert_eq(s.get_captain(1).banked_gold, 5)
	assert_eq(events.size(), 0)


func test_drenching_a_passer_pays_the_bounty_and_it_flees() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, Vector2(10.5, 2.5), 16, Merchant.Role.PASSER)
	_drench(v, m, 2)
	assert_eq(v.get_state().get_captain(2).banked_gold, 8)
	assert_eq(m.mode, Merchant.Mode.FLEEING)


func test_the_raid_penalty_for_own_ports_stays_25() -> void:
	assert_eq(SimConstants.RAID_PENALTY_OWN, 25)


func test_role_and_starting_cargo_survive_a_dictionary_round_trip() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, Vector2(10.5, 2.5), 7, Merchant.Role.PASSER)
	var copy: Merchant = Merchant.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	assert_not_null(copy)
	assert_eq(copy.role, Merchant.Role.PASSER)
	assert_eq(copy.starting_cargo, 7)


func test_same_seed_spawns_the_same_roles() -> void:
	for seed_value: int in [3, 8, 21]:
		var a: Merchant = _spawn_one(seed_value)
		var b: Merchant = _spawn_one(seed_value)
		assert_eq(a.role, b.role)
		assert_eq(StateHash.of(a.to_dict()), StateHash.of(b.to_dict()))
