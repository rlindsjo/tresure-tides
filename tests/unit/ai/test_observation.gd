extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
## Captain A's ship starts at (0,1) and sees x <= 5; captain B sits at (29,1).
const FAR: Vector2 = Vector2(20.5, 1.5)
const NEAR: Vector2 = Vector2(3.5, 1.5)


func _voyage(configure: Callable = Callable()) -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 1), Vector2i(29, 1)] as Array[Vector2i]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3), docks)
	if configure.is_valid():
		configure.call(m)
	return SimHelpers.quiet(Voyage.create(m, 3, 60.0, [SLOOP, SLOOP] as Array[int]))


func _obs(v: Voyage) -> Observation:
	var s: VoyageState = v.get_state()
	return Observation.build(s, s.captains[0].id)


func _merchant(position: Vector2) -> Merchant:
	var m := Merchant.new()
	m.id = 1
	m.position = position
	return m


func test_merchant_out_of_vision_is_hidden_then_seen_in_range() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var merchant: Merchant = _merchant(FAR)
	s.merchants.append(merchant)
	assert_eq(_obs(v).merchants.size(), 0)
	merchant.position = NEAR
	assert_eq(_obs(v).merchants.size(), 1)
	assert_eq(_obs(v).merchants[0]["id"], 1)


func test_treasure_is_hidden_until_known() -> void:
	var v: Voyage = _voyage(func(m: SeaMap) -> void:
		m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(20, 0), Vector2i(20, 1))] \
				as Array[TreasureSite])
	var s: VoyageState = v.get_state()
	assert_eq(s.treasure.size(), 1)
	assert_eq(_obs(v).treasure.size(), 0)
	s.captains[0].known_treasure.append(1)
	var obs: Observation = _obs(v)
	assert_eq(obs.treasure.size(), 1)
	assert_eq(obs.treasure[0]["access"], Vector2i(20, 1))


func _treasure_options(ai: AICaptain, obs: Observation) -> int:
	return ai.build_options(obs.own_ships[0], obs, {}).filter(
		func(o: AiOption) -> bool: return o.kind == AiOption.Kind.TREASURE).size()


func test_respawned_treasure_is_no_target_until_revealed_again() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 1), Vector2i(29, 1)] as Array[Vector2i]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3), docks)
	m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(3, 0), Vector2i(3, 1))] \
			as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 3, 600.0, [SLOOP, SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	s.next_bottle_tick = 1000000
	s.event = null
	var captain: Captain = s.captains[0]
	var ai := AICaptain.new(captain.id, captain.slot, 3, AiPath.new(s.map))
	captain.known_treasure.append(1)
	assert_eq(_treasure_options(ai, _obs(v)), 1, "a target while known and undug")
	SimHelpers.order_work(v, SimHelpers.put(v, captain.id, Vector2i(3, 1)), "treasure", 1)
	SimHelpers.step_n(v, SimConstants.DIG_BASE_TICKS)
	assert_true(s.treasure[0].dug)
	SimHelpers.step_n(v, s.treasure[0].respawn_at + 1 - s.tick)
	assert_false(s.treasure[0].dug)
	assert_eq(_obs(v).treasure.size(), 0)
	assert_eq(_treasure_options(ai, _obs(v)), 0)
	TreasureReveal.reveal_nearest(s, captain, Vector2i(3, 1), [] as Array[GameEvent])
	assert_eq(_obs(v).treasure.size(), 1)
	assert_eq(_treasure_options(ai, _obs(v)), 1)


func test_dropped_crate_on_an_unrevealed_cell_is_absent() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	DroppedCrateSystem.spawn(s, FAR, "wood", DroppedCrate.SOURCE_SHIP, -1)
	assert_eq(_obs(v).dropped.size(), 0)
	DroppedCrateSystem.spawn(s, NEAR, "fish", DroppedCrate.SOURCE_SHIP, -1)
	var obs: Observation = _obs(v)
	assert_eq(obs.dropped.size(), 1)
	assert_eq(obs.dropped[0]["kind"], "fish")


func test_claim_on_an_island_with_an_unrevealed_dock_is_absent_until_revealed() -> void:
	var v: Voyage = _voyage(func(m: SeaMap) -> void:
		m.islands = [SimHelpers.harbour(1, Vector2i(20, 0), Vector2i(20, 1))] \
				as Array[IslandSite])
	var s: VoyageState = v.get_state()
	assert_eq(s.claims.size(), 1)
	assert_eq(_obs(v).claims.size(), 0)
	s.captains[0].fog[1 * 30 + 20] = 1
	assert_eq(_obs(v).claims.size(), 1)


func test_rival_port_is_not_in_the_ports_list() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var obs: Observation = _obs(v)
	assert_eq(obs.ports.size(), 1)
	assert_eq(obs.ports[0]["key"], Ports.home_key(s.captains[0].id))


func test_respawning_crate_out_of_sight_counts_as_present_and_in_sight_as_absent() -> void:
	var v: Voyage = _voyage(func(m: SeaMap) -> void:
		m.crate_points = [Vector2i(3, 1)] as Array[Vector2i])
	var s: VoyageState = v.get_state()
	s.crates[0].respawn_at = 500
	assert_false(s.crates[0].is_present())
	assert_eq(_obs(v).crates.size(), 1, "revealed at the start")
	assert_false(_obs(v).crates[0]["present"], "in sight and respawning")
	s.ships[0].position = Vector2(13.5, 1.5)
	assert_true(_obs(v).crates[0]["present"], "out of sight: assumed present")


func test_owned_harbour_island_claim_carries_the_harbour_flag() -> void:
	var v: Voyage = _voyage(func(m: SeaMap) -> void:
		m.islands = [SimHelpers.harbour(1, Vector2i(2, 0), Vector2i(2, 1))] \
				as Array[IslandSite])
	var s: VoyageState = v.get_state()
	s.get_claim(1).owner = s.captains[0].id
	var obs: Observation = _obs(v)
	assert_eq(obs.claims.size(), 1)
	assert_eq(obs.claims[0]["owner"], s.captains[0].id)
	assert_eq(obs.claims[0]["harbour"], true)


func test_rival_ship_view_shows_cargo_count_and_drenched() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.ships[1].position = NEAR
	s.ships[1].cargo = ["wood", "fish"] as Array[String]
	s.ships[1].drenched_ticks = 5
	var rival: Dictionary = _obs(v).other_ships[0]
	assert_eq(rival["cargo_count"], 2)
	assert_true(rival["drenched"])


func test_merchant_view_shows_untouchable_and_cargo_count() -> void:
	var v: Voyage = _voyage()
	var merchant: Merchant = _merchant(NEAR)
	merchant.cargo = ["wood", "wood", "fish"] as Array[String]
	v.get_state().merchants.append(merchant)
	var view: Dictionary = _obs(v).merchants[0]
	assert_eq(view["cargo_count"], 3)
	assert_false(view["untouchable"])
	merchant.mode = Merchant.Mode.FLEEING
	assert_true(_obs(v).merchants[0]["untouchable"])


func test_port_recent_raid_is_true_for_under_thirty_seconds() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var key: String = Ports.home_key(s.captains[0].id)
	assert_false(_obs(v).ports[0]["recent_raid"], "never raided")
	s.tick = 1000
	s.port_last_raid_tick[key] = 401  # 599 ticks ago
	assert_true(_obs(v).ports[0]["recent_raid"])
	s.port_last_raid_tick[key] = 400  # 600 ticks ago
	assert_false(_obs(v).ports[0]["recent_raid"])


func test_observation_lists_every_home_dock_and_the_ship_target() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	s.ships[0].target_kind = "ship"
	s.ships[0].target_id = 9
	var obs: Observation = _obs(v)
	assert_eq(obs.home_docks, [Vector2i(0, 1), Vector2i(29, 1)] as Array[Vector2i])
	assert_eq(obs.own_ships[0]["target_kind"], "ship")
	assert_eq(obs.own_ships[0]["target_id"], 9)


func _wreck_state(v: Voyage, cargo: Array[String], gold: int) -> Wreck:
	var s: VoyageState = v.get_state()
	var w: Wreck = Wreck.from_site(SimHelpers.wreck_site(7, Vector2i(3, 0), cargo, gold, false,
		Vector2i(3, 1)))
	s.wrecks.append(w)
	return w


func test_wreck_contents_freeze_at_last_seen_out_of_sight() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var w: Wreck = _wreck_state(v, ["wood", "fish"] as Array[String], 4)
	var memory: Dictionary = {}
	var seen: Observation = Observation.build(s, s.captains[0].id, memory)
	assert_eq(seen.wrecks[0]["gold"], 4)
	# The ship sails out of sight; the cell stays revealed. The contents change.
	s.ships[0].position = Vector2(15.5, 1.5)
	w.gold = 1
	w.cargo.clear()
	var away: Observation = Observation.build(s, s.captains[0].id, memory)
	assert_eq(away.wrecks.size(), 1, "still revealed")
	assert_eq(away.wrecks[0]["gold"], 4, "frozen gold")
	assert_eq(away.wrecks[0]["cargo"], ["wood", "fish"], "frozen cargo")
	# Back in sight: live again.
	s.ships[0].position = Vector2(2.5, 1.5)
	var back: Observation = Observation.build(s, s.captains[0].id, memory)
	assert_eq(back.wrecks[0]["gold"], 1)
	assert_eq(back.wrecks[0]["cargo"], [])


func test_without_a_memory_wreck_contents_are_live() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var w: Wreck = _wreck_state(v, [] as Array[String], 4)
	Observation.build(s, s.captains[0].id)
	s.ships[0].position = Vector2(15.5, 1.5)
	w.gold = 2
	assert_eq(Observation.build(s, s.captains[0].id).wrecks[0]["gold"], 2)
