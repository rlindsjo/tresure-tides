extends GutTest
## Merchant hits, raid penalties and port safety recovery (spec M3 T5).
## Map: 40x10 sea, home docks at (0,5) and (39,5) (captains 1 and 2; centres
## (0.5,5.5) and (39.5,5.5)), harbour island 1 with its dock at (20,5). No
## merchant is due unless a test adds one.

const SLOOP: int = ShipClass.Kind.SLOOP
const FAR_DUE: int = 100000
## Far from both home docks (more than RAID_NEAR_TILES away).
const MID: Vector2 = Vector2(20.5, 5.5)


func _voyage() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 10),
		[Vector2i(0, 5), Vector2i(39, 5)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(20, 4), Vector2i(20, 5))] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 400.0, [SLOOP, SLOOP] as Array[int])
	v.get_state().next_merchant_tick = FAR_DUE
	return v


## A merchant docked and trading at home:2 (so it stays put) with `count` wood.
func _add(v: Voyage, pos: Vector2, count: int = 8) -> Merchant:
	var s: VoyageState = v.get_state()
	var m := Merchant.new()
	m.id = s.next_merchant_id
	s.next_merchant_id += 1
	m.position = pos
	for i: int in count:
		m.cargo.append("wood")
	m.mode = Merchant.Mode.TRADING
	m.trade_ticks = 100000
	m.port_key = "home:2"
	s.merchants.append(m)
	return m


func _hit(v: Voyage, m: Merchant, captain_id: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	MerchantSystem.hit(v.get_state(), NavGrid.new(v.get_state().map), m, captain_id, events)
	return events


func _safety(v: Voyage, key: String) -> int:
	return v.get_state().port_safety[key]


func _reasons(events: Array[GameEvent]) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in SimHelpers.of_type(events, PortSafety.EVENT_PORT_SAFETY_CHANGED):
		out.append("%s:%s" % [e.data["port_key"], e.data["reason"]])
	return out


func _ready_safety(v: Voyage) -> void:
	Ports.ensure_safety(v.get_state())


# --- hits and drench ---

func test_three_hits_drench_and_the_merchant_flees_dropping_two_two_and_the_rest() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, MID, 8)
	var drops: Array[int] = []
	for i: int in 3:
		var events: Array[GameEvent] = _hit(v, m, 1)
		drops.append(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_HIT)[0].data["dropped"])
		if i < 2:
			assert_ne(m.mode, Merchant.Mode.FLEEING)
			assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_DRENCHED).size(), 0)
		else:
			assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_DRENCHED).size(), 1)
	assert_eq(drops, [2, 2, 4] as Array[int])
	assert_eq(m.hits, 3)
	assert_eq(m.mode, Merchant.Mode.FLEEING)
	assert_true(m.cargo.is_empty())
	assert_false(m.path.is_empty(), "it flees along the shared grid to an edge")
	assert_eq(v.get_state().dropped.size(), 8)
	for c: DroppedCrate in v.get_state().dropped:
		assert_eq(c.source, DroppedCrate.SOURCE_MERCHANT)
		assert_eq(c.source_captain_id, -1)


func test_hits_drop_what_is_left_when_cargo_is_short() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, MID, 4)
	var drops: Array[int] = []
	for i: int in 3:
		drops.append(SimHelpers.of_type(_hit(v, m, 1),
			MerchantSystem.EVENT_MERCHANT_HIT)[0].data["dropped"])
	assert_eq(drops, [2, 2, 0] as Array[int])
	var one: Merchant = _add(v, MID, 1)
	assert_eq(SimHelpers.of_type(_hit(v, one, 1),
		MerchantSystem.EVENT_MERCHANT_HIT)[0].data["dropped"], 1)


func test_a_fleeing_merchant_cannot_be_hit() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, MID, 6)
	for i: int in 3:
		_hit(v, m, 1)
	var before: int = _safety(v, "home:1")
	assert_eq(_hit(v, m, 2).size(), 0)
	assert_eq(m.hits, 3)
	assert_eq(_safety(v, "home:1"), before)
	var leaving: Merchant = _add(v, MID, 3)
	leaving.mode = Merchant.Mode.LEAVING
	assert_eq(_hit(v, leaving, 1).size(), 0)
	assert_eq(leaving.hits, 0)


func test_a_fleeing_merchant_is_removed_at_the_edge() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, Vector2(2.5, 5.5), 6)
	for i: int in 3:
		_hit(v, m, 1)
	var left: Array[GameEvent] = []
	for i: int in 60:
		v.step()
		left.append_array(SimHelpers.of_type(v.drain_events(), MerchantSystem.EVENT_MERCHANT_LEFT))
	assert_eq(left.size(), 1)
	assert_true(v.get_state().merchants.is_empty())


# --- raid penalties ---

func test_first_hit_by_a_captain_costs_its_ports_25_and_only_once_per_merchant() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, MID)
	_hit(v, m, 1)
	assert_eq(_safety(v, "home:1"), 45)
	assert_eq(_safety(v, "home:2"), 70)
	_hit(v, m, 1)
	assert_eq(_safety(v, "home:1"), 45, "the same captain raids a merchant once")
	assert_eq(m.raiders, [1] as Array[int])


func test_two_raiders_on_one_merchant_each_pay_once() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, MID)
	_hit(v, m, 2)
	_hit(v, m, 1)
	assert_eq(_safety(v, "home:1"), 45)
	assert_eq(_safety(v, "home:2"), 45)
	assert_eq(m.raiders, [1, 2] as Array[int])


func test_raid_hurts_the_raiders_island_port_too() -> void:
	var v: Voyage = _voyage()
	v.get_state().claims[0].owner = 1
	v.get_state().claims[0].next_income_tick = FAR_DUE
	_ready_safety(v)
	# The island dock (20.5, 5.5) is where the merchant is: near penalty as well.
	var m: Merchant = _add(v, MID)
	var events: Array[GameEvent] = _hit(v, m, 1)
	assert_eq(_safety(v, "home:1"), 45)
	assert_eq(_safety(v, "island:1"), 70 - 25 - 10)
	assert_eq(_reasons(events), ["home:1:raid", "island:1:raid", "island:1:near_raid"])


func test_near_penalty_applies_to_every_hit_and_any_owner_at_exactly_8_tiles() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	# home:2 centre is (39.5, 5.5): x = 31.5 is exactly 8.0 away.
	var m: Merchant = _add(v, Vector2(31.5, 5.5))
	_hit(v, m, 1)
	assert_eq(_safety(v, "home:2"), 60)
	_hit(v, m, 1)
	assert_eq(_safety(v, "home:2"), 50, "near penalty on every hit")
	assert_eq(_safety(v, "home:1"), 45, "own penalty only on the first")


func test_near_penalty_does_not_apply_beyond_8_tiles() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, Vector2(31.49, 5.5))
	_hit(v, m, 1)
	assert_eq(_safety(v, "home:2"), 70)


func test_own_and_near_penalty_stack_on_one_hit() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var m: Merchant = _add(v, Vector2(4.5, 5.5))
	var events: Array[GameEvent] = _hit(v, m, 1)
	assert_eq(_safety(v, "home:1"), 35)
	assert_eq(_reasons(events), ["home:1:raid", "home:1:near_raid"])


func test_raid_penalty_clamps_at_zero_and_a_zero_port_emits_no_event() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	v.get_state().port_safety["home:1"] = 5
	var m: Merchant = _add(v, MID)
	var events: Array[GameEvent] = _hit(v, m, 1)
	assert_eq(_safety(v, "home:1"), 0)
	assert_eq(SimHelpers.of_type(events, PortSafety.EVENT_PORT_SAFETY_CHANGED)[0].data["new"], 0)
	var again: Merchant = _add(v, MID)
	events = _hit(v, again, 1)
	assert_eq(_safety(v, "home:1"), 0)
	assert_eq(SimHelpers.of_type(events, PortSafety.EVENT_PORT_SAFETY_CHANGED).size(), 0)


func test_port_safety_changed_event_carries_old_new_owner_and_reason() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	var events: Array[GameEvent] = _hit(v, _add(v, MID), 1)
	var e: GameEvent = SimHelpers.of_type(events, PortSafety.EVENT_PORT_SAFETY_CHANGED)[0]
	assert_eq(e.data, {"port_key": "home:1", "captain_id": 1, "old": 70, "new": 45,
		"reason": "raid"})


# --- refusal edge ---

func _trade_events(v: Voyage, ticks: int) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for i: int in ticks:
		v.step()
		out.append_array(SimHelpers.of_type(v.drain_events(), MerchantSystem.EVENT_MERCHANT_TRADED))
	return out


func _sailing_to_home2(v: Voyage) -> void:
	var s: VoyageState = v.get_state()
	var m := Merchant.new()
	m.id = s.next_merchant_id
	s.next_merchant_id += 1
	m.position = Vector2(36.5, 5.5)
	m.cargo = ["wood", "wood"] as Array[String]
	m.port_key = "home:2"
	m.path = [Vector2i(37, 5), Vector2i(38, 5), Vector2i(39, 5)] as Array[Vector2i]
	s.merchants.append(m)


func test_merchant_trades_at_safety_30_but_refuses_at_29() -> void:
	var trades: Array[int] = []
	for safety: int in [30, 29]:
		var v: Voyage = _voyage()
		_ready_safety(v)
		v.get_state().port_safety["home:2"] = safety
		_sailing_to_home2(v)
		# Zero home:1 so a refused merchant has no port to trade at.
		v.get_state().port_safety["home:1"] = 0
		var traded: Array[GameEvent] = _trade_events(v, 100)
		trades.append(traded.size())
		if safety == 30:
			assert_eq(traded[0].data["captain_id"], 2)
	assert_eq(trades, [1, 0] as Array[int])


# --- recovery ---

func test_ports_recover_5_on_the_recover_tick_only() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	v.get_state().port_safety["home:1"] = 50
	SimHelpers.step_n(v, 200)  # ticks 0..199 ran
	v.drain_events()
	assert_eq(_safety(v, "home:1"), 50, "no recovery at tick 0 or 199")
	v.step()  # tick 200
	assert_eq(_safety(v, "home:1"), 55)
	assert_eq(_safety(v, "home:2"), 75)
	SimHelpers.step_n(v, 199)
	assert_eq(_safety(v, "home:1"), 55, "next one at tick 400")
	v.step()
	assert_eq(_safety(v, "home:1"), 60)


func test_recovery_emits_events_and_caps_at_100() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	v.get_state().port_safety["home:1"] = 98
	v.get_state().port_safety["home:2"] = 100
	var events: Array[GameEvent] = SimHelpers.run_events(v, 201)
	assert_eq(_safety(v, "home:1"), 100)
	assert_eq(_safety(v, "home:2"), 100)
	assert_eq(_reasons(events), ["home:1:recovery"])


func test_a_recent_raid_blocks_recovery_for_that_port_only() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	SimHelpers.step_n(v, 100)
	_hit(v, _add(v, Vector2(4.5, 5.5)), 1)  # home:1 -35 at tick 100
	assert_eq(_safety(v, "home:1"), 35)
	SimHelpers.step_n(v, 101)  # tick 200 ran: raid was 100 ticks ago
	assert_eq(_safety(v, "home:1"), 35, "blocked")
	assert_eq(_safety(v, "home:2"), 75, "other ports recover")
	SimHelpers.step_n(v, 200)  # tick 400 ran: raid was 300 ticks ago
	assert_eq(_safety(v, "home:1"), 40)


func test_a_raid_exactly_one_recover_period_ago_does_not_block() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	_hit(v, _add(v, MID), 1)  # tick 0
	assert_eq(_safety(v, "home:1"), 45)
	SimHelpers.step_n(v, 201)
	assert_eq(_safety(v, "home:1"), 50)


# --- shooting merchants through the cannons ---

func _shooter(v: Voyage, cell: Vector2i) -> Ship:
	var ship: Ship = v.get_state().first_ship_of(1)
	ship.position = Vector2(cell) + Vector2(0.5, 0.5)
	return ship


func _target_cmd(v: Voyage, target_id: int, kind: String = TargetCommand.KIND_MERCHANT) -> TargetCommand:
	var c := TargetCommand.new()
	c.captain_id = 1
	c.ship_id = SimHelpers.ship_id_of(v, 1)
	c.tick = v.get_state().tick
	c.target_kind = kind
	c.target_id = target_id
	return c


func test_a_ship_shoots_a_merchant_and_the_hit_drops_cargo_and_raids() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, MID, 6)
	_shooter(v, Vector2i(15, 5))
	assert_true(v.submit(_target_cmd(v, m.id)))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 30)
	assert_eq(SimHelpers.of_type(events, MerchantSystem.EVENT_MERCHANT_HIT).size(), 1)
	assert_eq(m.hits, 1)
	assert_eq(m.cargo.size(), 4)
	assert_eq(v.get_state().dropped.size(), 2)
	assert_eq(_safety(v, "home:1"), 45)
	assert_eq(SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED).size(), 0)


func test_target_merchant_rejections() -> void:
	var v: Voyage = _voyage()
	var near: Merchant = _add(v, MID)
	var far: Merchant = _add(v, Vector2(35.5, 1.5))
	var fleeing: Merchant = _add(v, MID)
	fleeing.mode = Merchant.Mode.FLEEING
	_shooter(v, Vector2i(15, 5))
	for id: int in [999, far.id, fleeing.id, near.id]:
		assert_true(v.submit(_target_cmd(v, id)))
	var reasons: Array[String] = []
	v.step()
	for e: GameEvent in SimHelpers.of_type(v.drain_events(), CommandSystem.EVENT_ORDER_REJECTED):
		reasons.append(e.data["reason"])
	assert_eq(reasons, ["no_target", "not_visible", "no_target"] as Array[String])
	assert_eq(v.get_state().first_ship_of(1).target_id, near.id)


func test_a_ship_loses_a_merchant_target_when_it_starts_fleeing() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, MID, 6)
	var ship: Ship = _shooter(v, Vector2i(15, 5))
	ship.target_kind = TargetCommand.KIND_MERCHANT
	ship.target_id = m.id
	m.mode = Merchant.Mode.FLEEING
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_TARGET_LOST).size(), 1)
	assert_eq(ship.target_kind, "")


func test_a_ball_in_flight_misses_a_merchant_that_began_fleeing() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, MID, 6)
	var ship: Ship = _shooter(v, Vector2i(15, 5))
	ship.target_kind = TargetCommand.KIND_MERCHANT
	ship.target_id = m.id
	v.step()
	assert_eq(v.get_state().balls.size(), 1)
	m.mode = Merchant.Mode.FLEEING
	var events: Array[GameEvent] = SimHelpers.run_events(v, 30)
	var missed: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_MISSED)
	assert_eq(missed.size(), 1)
	assert_eq(missed[0].data["reason"], CannonSystem.MISS_GONE)
	assert_eq(m.hits, 0)


func test_three_cannon_hits_drench_a_merchant_end_to_end() -> void:
	var v: Voyage = _voyage()
	var m: Merchant = _add(v, MID, 8)
	var ship: Ship = _shooter(v, Vector2i(15, 5))
	ship.target_kind = TargetCommand.KIND_MERCHANT
	ship.target_id = m.id
	var drenched: int = 0
	for i: int in 400:
		v.step()
		drenched += SimHelpers.of_type(v.drain_events(),
			MerchantSystem.EVENT_MERCHANT_DRENCHED).size()
	assert_eq(drenched, 1)
	assert_eq(ship.target_kind, "", "the target is dropped once the merchant flees")


# --- state ---

func test_port_last_raid_tick_round_trips_and_rejects_bad_entries() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	_hit(v, _add(v, MID), 1)
	var d: Dictionary = JSON.parse_string(JSON.stringify(v.get_state().to_dict()))
	var back: VoyageState = VoyageState.from_dict(d)
	assert_not_null(back)
	assert_eq(back.port_last_raid_tick, {"home:1": 0})
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(v.get_state().to_dict()))
	for bad: Variant in [{"nope:1": 3}, {"home:1": -1}, {"home:1": 1.5}, {"home:1": "x"}]:
		var broken: Dictionary = JSON.parse_string(JSON.stringify(v.get_state().to_dict()))
		broken["port_last_raid_tick"] = bad
		assert_null(VoyageState.from_dict(broken), str(bad))
	var missing: Dictionary = d.duplicate(true)
	missing.erase("port_last_raid_tick")
	assert_null(VoyageState.from_dict(missing))


func test_raid_voyage_is_deterministic() -> void:
	var hashes: Array[String] = []
	for run: int in 2:
		var v: Voyage = _voyage()
		var m: Merchant = _add(v, MID, 8)
		var ship: Ship = _shooter(v, Vector2i(15, 5))
		ship.target_kind = TargetCommand.KIND_MERCHANT
		ship.target_id = m.id
		SimHelpers.step_n(v, 450)
		hashes.append(StateHash.of(v.get_state().to_dict()))
	assert_eq(hashes[0], hashes[1])


# --- review round 1 ---

func test_near_only_raid_blocks_recovery() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	v.get_state().port_safety["home:2"] = 50
	SimHelpers.step_n(v, 1)
	_hit(v, _add(v, Vector2(35.5, 5.5)), 1)  # tick 1: home:2 -10 (near)
	SimHelpers.step_n(v, 200)
	assert_eq(_safety(v, "home:2"), 40, "blocked at tick 200")


func test_raid_199_ticks_before_recovery_still_blocks_and_a_clamped_port_is_blocked() -> void:
	var v: Voyage = _voyage()
	_ready_safety(v)
	v.get_state().port_safety["home:1"] = 0
	SimHelpers.step_n(v, 1)
	_hit(v, _add(v, MID), 1)  # tick 1, home:1 stays 0 (clamped)
	SimHelpers.step_n(v, 200)  # tick 200 ran
	assert_eq(_safety(v, "home:1"), 0)


func test_claiming_an_island_clears_the_old_raid_block() -> void:
	var v: Voyage = _voyage()
	v.get_state().port_last_raid_tick["island:1"] = 0
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(20, 5))
	assert_not_null(ship)
	assert_true(v.submit(SimHelpers.claim(v, 1, 0, 1)))
	SimHelpers.step_n(v, 100)
	assert_eq(v.get_state().claims[0].owner, 1)
	assert_false(v.get_state().port_last_raid_tick.has("island:1"))
