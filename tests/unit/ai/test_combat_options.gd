extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 11
## Ship stands at SHIP_CELL; the own home dock is (0,1), so x <= 6 is its zone.
const SHIP_CELL: Vector2i = Vector2i(20, 1)
const SHIP_POS: Vector2 = Vector2(20.5, 1.5)
const NEAR_TARGET: Vector2 = Vector2(15.5, 1.5)
const BULLY: Dictionary = {"raid_merchant": 1.8, "explore": 0.0}
const TRADER: Dictionary = {"raid_merchant": 0.0, "explore": 0.0}


## One captain, one ship placed at SHIP_CELL on a 40x3 sea with no loot.
func _setup() -> Dictionary:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 3),
			[Vector2i(0, 1), Vector2i(39, 1)] as Array[Vector2i])
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP, SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var ai := AICaptain.new(s.captains[0].id, s.captains[0].slot, SEED, AiPath.new(m))
	var obs: Observation = Observation.build(s, s.captains[0].id)
	obs.tick = obs.tick - obs.tick % AICaptain.DECISION_TICKS + obs.slot % AICaptain.DECISION_TICKS
	obs.own_ships[0]["cell"] = SHIP_CELL
	obs.own_ships[0]["position"] = SHIP_POS
	obs.own_ships[0]["stopped"] = true
	return {"ai": ai, "obs": obs}


func _merchant(id: int, position: Vector2, cargo: int = 6, untouchable: bool = false) -> Dictionary:
	return {"id": id, "position": position, "port_key": "", "untouchable": untouchable,
		"cargo_count": cargo}


func _rich(id: int, position: Vector2, starting: int, hits: int = 0, role: int = 0) -> Dictionary:
	var m: Dictionary = _merchant(id, position, starting)
	m["starting_cargo"] = starting
	m["hits"] = hits
	m["role"] = role
	return m


func _value_of(d: Dictionary, id: int) -> float:
	var obs: Observation = d["obs"]
	for o: AiOption in (d["ai"] as AICaptain).build_options(obs.own_ships[0], obs, {}):
		if o.kind == AiOption.Kind.RAID_MERCHANT and o.target_id == id:
			return o.value
	return -1.0


func _rival(id: int, position: Vector2, cargo: int = 3, drenched: bool = false) -> Dictionary:
	return {"id": id, "captain_id": 99, "ship_class": SLOOP, "position": position,
		"cargo_count": cargo, "drenched": drenched}


func _drop(id: int, position: Vector2, expires: int) -> Dictionary:
	return {"id": id, "position": position, "kind": "wood", "expires_tick": expires}


func _kinds(d: Dictionary, weights: Dictionary = Personality.DEFAULT) -> Array[int]:
	var ai: AICaptain = d["ai"]
	ai.weights = weights
	var out: Array[int] = []
	for o: AiOption in ai.build_options((d["obs"] as Observation).own_ships[0], d["obs"], {}):
		out.append(o.kind)
	return out


func _think(d: Dictionary) -> Array[Command]:
	return (d["ai"] as AICaptain).think((d["obs"] as Observation).tick, d["obs"])


func _count(cmds: Array[Command], script: Script) -> int:
	var n: int = 0
	for c: Command in cmds:
		if is_instance_of(c, script):
			n += 1
	return n


# --- raid merchant ---

func test_visible_merchant_with_cargo_gives_a_raid_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, NEAR_TARGET))
	assert_has(_kinds(d), AiOption.Kind.RAID_MERCHANT)


func test_no_visible_merchant_gives_no_raid_option() -> void:
	assert_does_not_have(_kinds(_setup()), AiOption.Kind.RAID_MERCHANT)


func test_untouchable_merchant_gives_no_raid_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, NEAR_TARGET, 6, true))
	assert_does_not_have(_kinds(d), AiOption.Kind.RAID_MERCHANT)


func test_merchant_without_cargo_gives_no_raid_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, NEAR_TARGET, 0))
	assert_does_not_have(_kinds(d), AiOption.Kind.RAID_MERCHANT)


func test_merchant_in_a_home_zone_gives_no_raid_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, Vector2(3.5, 1.5)))
	assert_does_not_have(_kinds(d), AiOption.Kind.RAID_MERCHANT)


func test_trader_weight_never_raids_where_a_bully_weight_does() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, NEAR_TARGET))
	assert_does_not_have(_kinds(d, TRADER), AiOption.Kind.RAID_MERCHANT)
	assert_has(_kinds(d, BULLY), AiOption.Kind.RAID_MERCHANT)
	var ai: AICaptain = d["ai"]
	ai.weights = BULLY
	var obs: Observation = d["obs"]
	assert_eq(ai.choose(obs.own_ships[0], obs, {}).kind, AiOption.Kind.RAID_MERCHANT)
	ai.weights = TRADER
	assert_eq(ai.choose(obs.own_ships[0], obs, {}).kind, AiOption.Kind.IDLE)


func test_raid_near_an_own_port_is_worth_less_than_far_from_it() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var near: float = CombatOptions.raid_safety_cost(obs, Personality.DEFAULT, Vector2(8.5, 1.5))
	var far: float = CombatOptions.raid_safety_cost(obs, Personality.DEFAULT, Vector2(30.5, 1.5))
	assert_gt(near, far)
	assert_almost_eq(far, 0.25 * CombatOptions.PORT_TRADE_ESTIMATE, 0.0001)


func test_raid_sails_to_four_and_a_half_tiles_and_targets_in_range() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, Vector2(13.5, 1.5)))  # exactly 7.0 away
	var cmds: Array[Command] = _think(d)
	assert_eq(_count(cmds, SailToCommand), 1)
	assert_eq(_count(cmds, TargetCommand), 1)
	var sail: SailToCommand = cmds[0]
	assert_eq(sail.target, Vector2i(17, 1))
	var target: TargetCommand = cmds[1]
	assert_eq(target.target_kind, TargetCommand.KIND_MERCHANT)
	assert_eq(target.target_id, 1)
	assert_eq(target.aim_offset, Vector2.ZERO)


func test_target_command_is_not_sent_just_outside_cannon_range_plus_one() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, Vector2(13.49, 1.5)))  # 7.01
	var cmds: Array[Command] = _think(d)
	assert_eq(_count(cmds, SailToCommand), 1)
	assert_eq(_count(cmds, TargetCommand), 0)


func test_target_command_is_not_resent_when_the_ship_already_aims_there() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, NEAR_TARGET))
	obs.own_ships[0]["target_kind"] = TargetCommand.KIND_MERCHANT
	obs.own_ships[0]["target_id"] = 1
	assert_eq(_count(_think(d), TargetCommand), 0)
	obs.own_ships[0]["target_id"] = 2
	obs.tick += AICaptain.DECISION_TICKS
	assert_eq(_count(_think(d), TargetCommand), 1, "retargets when the ship aims elsewhere")


func test_moving_merchant_makes_the_ship_sail_again() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, Vector2(10.5, 1.5)))
	assert_eq(_count(_think(d), SailToCommand), 1)
	obs.own_ships[0]["stopped"] = false
	obs.own_ships[0]["has_order"] = true
	obs.tick += AICaptain.DECISION_TICKS
	assert_eq(_count(_think(d), SailToCommand), 0, "same target cell: keep sailing")
	obs.merchants[0]["position"] = Vector2(8.5, 1.5)
	obs.tick += AICaptain.DECISION_TICKS
	assert_eq(_count(_think(d), SailToCommand), 1, "the goal cell moved")


func test_drenched_ship_sends_no_target_command() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, NEAR_TARGET))
	obs.own_ships[0]["drenched"] = true
	assert_eq(_think(d).size(), 0)
	var option := AiOption.make(AiOption.Kind.RAID_MERCHANT, SHIP_CELL, 1, 1)
	option.aim_kind = TargetCommand.KIND_MERCHANT
	option.aim_id = 1
	option.aim_position = NEAR_TARGET
	assert_false(CombatOptions.in_target_range(obs.own_ships[0], option, obs))


func test_never_targets_inside_a_home_zone() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var option := AiOption.make(AiOption.Kind.CHASE_RIVAL, SHIP_CELL, 1, 1)
	option.aim_kind = TargetCommand.KIND_SHIP
	option.aim_id = 1
	option.aim_position = Vector2(6.5, 1.5)  # 6.0 from the dock centre: inside
	assert_false(CombatOptions.in_target_range(obs.own_ships[0], option, obs))
	option.aim_position = Vector2(14.5, 1.5)
	assert_true(CombatOptions.in_target_range(obs.own_ships[0], option, obs))


# --- chase rival ---

func test_rival_carrying_cargo_gives_a_chase_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).other_ships.append(_rival(50, NEAR_TARGET))
	assert_has(_kinds(d), AiOption.Kind.CHASE_RIVAL)


func test_rival_without_cargo_gives_no_chase_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).other_ships.append(_rival(50, NEAR_TARGET, 0))
	assert_does_not_have(_kinds(d), AiOption.Kind.CHASE_RIVAL)


func test_drenched_rival_gives_no_chase_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).other_ships.append(_rival(50, NEAR_TARGET, 3, true))
	assert_does_not_have(_kinds(d), AiOption.Kind.CHASE_RIVAL)


func test_rival_in_its_home_zone_gives_no_chase_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.home_docks.append(Vector2i(39, 1))
	obs.other_ships.append(_rival(50, Vector2(36.5, 1.5)))
	assert_does_not_have(_kinds(d), AiOption.Kind.CHASE_RIVAL)


func test_chase_targets_the_rival_ship() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).other_ships.append(_rival(50, NEAR_TARGET))
	var cmds: Array[Command] = _think(d)
	var target: TargetCommand = cmds[cmds.size() - 1]
	assert_eq(target.target_kind, TargetCommand.KIND_SHIP)
	assert_eq(target.target_id, 50)


func test_friendly_ship_near_a_chased_rival_lowers_the_risk() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.other_ships.append(_rival(50, NEAR_TARGET))
	obs.other_ships.append(_rival(51, Vector2(15.5, 2.5), 0))
	obs.other_ships.append(_rival(52, Vector2(15.5, 0.5), 0))
	var lone: AiOption = _first(d, AiOption.Kind.CHASE_RIVAL)
	var friend: Dictionary = obs.own_ships[0].duplicate(true)
	friend["id"] = 77
	friend["position"] = Vector2(14.5, 1.5)
	obs.own_ships.append(friend)
	var backed: AiOption = _first(d, AiOption.Kind.CHASE_RIVAL)
	assert_gt(lone.risk, 0.0)
	assert_lt(backed.risk, lone.risk)


func _first(d: Dictionary, kind: int) -> AiOption:
	var obs: Observation = d["obs"]
	for o: AiOption in (d["ai"] as AICaptain).build_options(obs.own_ships[0], obs, {}):
		if o.kind == kind:
			return o
	return null


# --- guard port ---

func test_recently_raided_port_with_a_rival_near_gives_a_guard_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["recent_raid"] = true
	obs.ports[0]["safety"] = 50
	obs.other_ships.append(_rival(50, Vector2(8.5, 1.5), 0))
	var guard: AiOption = _first(d, AiOption.Kind.GUARD_PORT)
	assert_not_null(guard)
	assert_eq(guard.target_key(), "guard:" + obs.ports[0]["key"])
	assert_almost_eq(guard.value, 5.0, 0.0001)
	assert_eq(guard.aim_id, 50)


func test_guard_cell_is_three_tiles_from_a_non_home_port() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["is_home"] = false
	obs.ports[0]["cell"] = Vector2i(12, 1)
	obs.ports[0]["recent_raid"] = true
	obs.other_ships.append(_rival(50, Vector2(18.5, 1.5), 0))
	assert_eq(_first(d, AiOption.Kind.GUARD_PORT).cell, Vector2i(15, 1))


func test_rival_with_cargo_near_a_safe_port_gives_a_guard_option_with_floor_value() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["safety"] = 100
	obs.other_ships.append(_rival(50, Vector2(8.5, 1.5), 2))
	assert_almost_eq(_first(d, AiOption.Kind.GUARD_PORT).value, CombatOptions.GUARD_MIN_VALUE, 0.0001)


func test_no_visible_rival_gives_no_guard_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).ports[0]["recent_raid"] = true
	assert_does_not_have(_kinds(d), AiOption.Kind.GUARD_PORT)


func test_empty_rival_near_a_port_that_was_not_raided_gives_no_guard_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).other_ships.append(_rival(50, Vector2(8.5, 1.5), 0))
	assert_does_not_have(_kinds(d), AiOption.Kind.GUARD_PORT)


func test_rival_beyond_ten_tiles_of_the_port_gives_no_guard_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["recent_raid"] = true
	obs.other_ships.append(_rival(50, Vector2(11.0, 1.5), 3))
	assert_does_not_have(_kinds(d), AiOption.Kind.GUARD_PORT)


# --- grab dropped ---

func test_reachable_dropped_crate_gives_a_grab_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.dropped.append(_drop(3, Vector2(16.5, 1.5), obs.tick + 600))
	var grab: AiOption = _first(d, AiOption.Kind.GRAB_DROPPED)
	assert_not_null(grab)
	assert_eq(grab.cell, Vector2i(16, 1))
	assert_eq(grab.target_key(), "dropped:3")


func test_dropped_crate_about_to_expire_gives_no_grab_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.dropped.append(_drop(3, Vector2(2.5, 1.5), obs.tick + 20))
	assert_does_not_have(_kinds(d), AiOption.Kind.GRAB_DROPPED)


func test_full_hold_gives_no_grab_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.dropped.append(_drop(3, Vector2(16.5, 1.5), obs.tick + 600))
	var full: Array = []
	for i: int in obs.own_ships[0]["slots"]:
		full.append("wood")
	obs.own_ships[0]["cargo"] = full
	assert_does_not_have(_kinds(d), AiOption.Kind.GRAB_DROPPED)


func test_grab_sends_a_sail_order_and_no_target() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.dropped.append(_drop(3, Vector2(16.5, 1.5), obs.tick + 600))
	var cmds: Array[Command] = _think(d)
	assert_eq(_count(cmds, SailToCommand), 1)
	assert_eq(_count(cmds, TargetCommand), 0)


# --- fleet, determinism, real voyage ---

func test_two_ships_do_not_raid_the_same_merchant() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var second: Dictionary = obs.own_ships[0].duplicate(true)
	second["id"] = 101
	obs.own_ships.append(second)
	obs.merchants.append(_merchant(1, NEAR_TARGET))
	var cmds: Array[Command] = _think(d)
	assert_eq(_count(cmds, TargetCommand), 1)
	assert_eq(_count(cmds, SailToCommand), 1)


func test_same_observation_gives_the_same_commands() -> void:
	var out: Array = []
	for i: int in 2:
		var d: Dictionary = _setup()
		var obs: Observation = d["obs"]
		obs.merchants.append(_merchant(1, NEAR_TARGET))
		obs.other_ships.append(_rival(50, Vector2(16.5, 1.5)))
		obs.dropped.append(_drop(3, Vector2(18.5, 1.5), obs.tick + 600))
		var dicts: Array = []
		for c: Command in _think(d):
			dicts.append(c.to_dict())
		out.append(dicts)
	assert_eq(out[0], out[1])
	assert_gt((out[0] as Array).size(), 0)


func test_commands_are_accepted_by_a_real_voyage() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 3),
			[Vector2i(0, 1), Vector2i(39, 1)] as Array[Vector2i])
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP, SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var ship: Ship = s.ships[0]
	ship.position = SHIP_POS
	var merchant := Merchant.new()
	merchant.id = 1
	merchant.position = Vector2(16.5, 1.5)
	merchant.cargo = ["wood", "wood", "fish", "fish"] as Array[String]
	merchant.port_key = Ports.home_key(s.captains[1].id)
	merchant.mode = Merchant.Mode.TRADING
	merchant.trade_ticks = 100000
	s.merchants.append(merchant)
	var ai := AICaptain.new(s.captains[0].id, s.captains[0].slot, SEED, AiPath.new(m))
	var sent: int = 0
	for i: int in 60:
		for cmd: Command in ai.think(s.tick, Observation.build(s, ai.captain_id)):
			assert_true(v.submit(cmd), "command accepted by Voyage.submit")
			sent += 1
		v.step()
	assert_gt(sent, 0)
	assert_eq(ship.target_kind, TargetCommand.KIND_MERCHANT)
	assert_eq(ship.target_id, 1)


# --- review fixes ---

func _kinds_taken(d: Dictionary, taken: Dictionary) -> Array[int]:
	var obs: Observation = d["obs"]
	var out: Array[int] = []
	for o: AiOption in (d["ai"] as AICaptain).build_options(obs.own_ships[0], obs, taken):
		out.append(o.kind)
	return out


func test_raid_stop_cell_is_outside_the_home_zone() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cell"] = Vector2i(2, 1)
	obs.own_ships[0]["position"] = Vector2(2.5, 1.5)
	obs.merchants.append(_merchant(1, Vector2(10.5, 1.5)))
	var raid: AiOption = _first(d, AiOption.Kind.RAID_MERCHANT)
	assert_not_null(raid)
	assert_ne(raid.cell, Vector2i(6, 1), "x = 6 is inside the home zone")
	assert_eq(raid.cell, Vector2i(7, 1))
	assert_false(CombatOptions.in_home_zone(obs, Vector2(raid.cell) + Vector2(0.5, 0.5)))


func test_guard_cell_for_a_home_port_is_seven_tiles_out() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["recent_raid"] = true
	obs.other_ships.append(_rival(50, Vector2(8.5, 1.5), 0))
	assert_eq(_first(d, AiOption.Kind.GUARD_PORT).cell, Vector2i(7, 1))


func test_grab_is_offered_one_tick_before_expiry_and_not_at_expiry() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.own_ships[0]["speed"] = 1.0  # 4 steps to the crate = 80 ticks
	obs.dropped.append(_drop(3, Vector2(16.5, 1.5), obs.tick + 80))
	assert_does_not_have(_kinds(d), AiOption.Kind.GRAB_DROPPED)
	obs.dropped[0]["expires_tick"] = obs.tick + 81
	assert_has(_kinds(d), AiOption.Kind.GRAB_DROPPED)


func test_taken_rival_key_suppresses_the_chase_option() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).other_ships.append(_rival(50, NEAR_TARGET))
	assert_has(_kinds_taken(d, {}), AiOption.Kind.CHASE_RIVAL)
	assert_does_not_have(_kinds_taken(d, {"rival:50": true}), AiOption.Kind.CHASE_RIVAL)


func test_taken_guard_key_suppresses_the_guard_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["recent_raid"] = true
	obs.other_ships.append(_rival(50, Vector2(8.5, 1.5), 0))
	assert_has(_kinds_taken(d, {}), AiOption.Kind.GUARD_PORT)
	var taken: Dictionary = {}
	taken["guard:" + obs.ports[0]["key"]] = true
	assert_does_not_have(_kinds_taken(d, taken), AiOption.Kind.GUARD_PORT)


func test_taken_dropped_key_suppresses_the_grab_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.dropped.append(_drop(3, Vector2(16.5, 1.5), obs.tick + 600))
	assert_has(_kinds_taken(d, {}), AiOption.Kind.GRAB_DROPPED)
	assert_does_not_have(_kinds_taken(d, {"dropped:3": true}), AiOption.Kind.GRAB_DROPPED)


func test_guard_ignores_a_drenched_rival_and_picks_the_next_one() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["recent_raid"] = true
	obs.other_ships.append(_rival(50, Vector2(7.5, 1.5), 0, true))
	assert_does_not_have(_kinds(d), AiOption.Kind.GUARD_PORT)
	obs.other_ships.append(_rival(51, Vector2(9.5, 1.5), 0))
	assert_eq(_first(d, AiOption.Kind.GUARD_PORT).aim_id, 51)


func test_guard_ignores_a_rival_inside_a_home_zone() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.ports[0]["recent_raid"] = true
	obs.other_ships.append(_rival(50, Vector2(3.5, 1.5), 0))
	assert_does_not_have(_kinds(d), AiOption.Kind.GUARD_PORT)
	obs.other_ships.append(_rival(51, Vector2(9.5, 1.5), 0))
	assert_eq(_first(d, AiOption.Kind.GUARD_PORT).aim_id, 51)


# --- raid nearness, free slot and aim lead (M3-T19) ---

func _raid_value(d: Dictionary) -> float:
	for o: AiOption in (d["ai"] as AICaptain).build_options(
			(d["obs"] as Observation).own_ships[0], d["obs"], {}):
		if o.kind == AiOption.Kind.RAID_MERCHANT:
			return o.value
	return -1.0


func test_raid_value_doubles_for_a_merchant_within_the_near_radius() -> void:
	assert_almost_eq(CombatOptions.raid_value(4.0, CombatOptions.RAID_NEAR_TILES),
			4.0 * CombatOptions.RAID_NEAR_FACTOR, 0.0001)
	assert_almost_eq(CombatOptions.raid_value(4.0, CombatOptions.RAID_NEAR_TILES + 0.01),
			4.0, 0.0001)


func test_nearness_never_makes_a_raid_that_does_not_pay_worth_doing() -> void:
	assert_eq(CombatOptions.raid_value(0.0, 1.0), 0.0)
	assert_eq(CombatOptions.raid_value(-2.0, 1.0), 0.0)


func test_near_merchant_raid_is_worth_more_than_the_same_merchant_far() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	(d["ai"] as AICaptain).weights = BULLY
	obs.merchants.append(_merchant(1, Vector2(30.5, 1.5)))  # exactly 10 tiles: near
	var near: float = _raid_value(d)
	obs.merchants[0]["position"] = Vector2(30.6, 1.5)  # 10.1 tiles: not near
	var far: float = _raid_value(d)
	assert_gt(far, 0.0)
	assert_almost_eq(near, far * CombatOptions.RAID_NEAR_FACTOR, 0.01)


func test_near_merchant_raid_outscores_a_crate_beside_the_ship() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.crates.append({"id": 1, "tile": Vector2i(21, 1), "landing": Vector2i(21, 1),
		"kind": "fish", "present": true})
	obs.merchants.append(_merchant(1, Vector2(28.5, 1.5), 2))
	var ai: AICaptain = d["ai"]
	ai.weights = {"raid_merchant": 1.0, "explore": 0.0}
	assert_eq(ai.choose(obs.own_ships[0], obs, {}).kind, AiOption.Kind.RAID_MERCHANT)


func test_trader_never_raids_even_a_near_merchant() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, Vector2(21.5, 1.5), 8))
	assert_does_not_have(_kinds(d, TRADER), AiOption.Kind.RAID_MERCHANT)
	assert_does_not_have(_kinds(d, Personality.by_name("trader")), AiOption.Kind.RAID_MERCHANT)


func test_full_ship_does_not_raid() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, NEAR_TARGET))
	obs.own_ships[0]["cargo"] = ["wood", "wood"]
	assert_has(_kinds(d, BULLY), AiOption.Kind.RAID_MERCHANT, "one slot free")
	obs.own_ships[0]["cargo"] = ["wood", "wood", "wood"]
	assert_does_not_have(_kinds(d, BULLY), AiOption.Kind.RAID_MERCHANT)


func test_opportunist_raids_with_a_full_hold_to_hurt_rival_ports() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, NEAR_TARGET))
	obs.own_ships[0]["cargo"] = ["wood", "wood", "wood"]
	assert_has(_kinds(d, Personality.by_name("opportunist")), AiOption.Kind.RAID_MERCHANT)
	assert_has(_kinds(d, {"raid_merchant": 1.8, "explore": 0.0, "raid_rival_port_bonus": 1.01}),
			AiOption.Kind.RAID_MERCHANT)
	assert_does_not_have(_kinds(d, {"raid_merchant": 1.8, "explore": 0.0,
			"raid_rival_port_bonus": 1.0}), AiOption.Kind.RAID_MERCHANT, "bonus 1: no exception")


func test_aims_at_compares_the_ships_target_with_the_option() -> void:
	var d: Dictionary = _setup()
	var view: Dictionary = (d["obs"] as Observation).own_ships[0]
	var option := AiOption.make(AiOption.Kind.RAID_MERCHANT, SHIP_CELL, 1, 1)
	option.aim_kind = TargetCommand.KIND_MERCHANT
	option.aim_id = 1
	view["target_kind"] = TargetCommand.KIND_MERCHANT
	view["target_id"] = 1
	assert_true(CombatOptions.aims_at(view, option))
	view["target_id"] = 2
	assert_false(CombatOptions.aims_at(view, option))
	view["target_id"] = 1
	view["target_kind"] = TargetCommand.KIND_SHIP
	assert_false(CombatOptions.aims_at(view, option))


func test_lead_is_velocity_times_ball_flight_time_and_capped() -> void:
	var lead: Vector2 = CombatOptions.lead_offset(Vector2.ZERO, Vector2(6, 0), Vector2(0, 2.5))
	assert_almost_eq(lead.y, 2.5 * 6.0 / SimConstants.BALL_SPEED_TILES_PER_S, 0.0001)
	var fast: Vector2 = CombatOptions.lead_offset(Vector2.ZERO, Vector2(6, 0), Vector2(0, 50))
	assert_lt(fast.length(), SimConstants.MAX_AIM_OFFSET_TILES)


## A merchant seen 5 tiles from the ship, then again one decision later having
## moved `step` tiles along y. Returns the commands of the second decision.
func _merchant_moves(d: Dictionary, step: float) -> Array[Command]:
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, Vector2(15.5, 1.0)))
	_think(d)
	obs.own_ships[0]["target_kind"] = TargetCommand.KIND_MERCHANT
	obs.own_ships[0]["target_id"] = 1
	obs.merchants[0]["position"] = Vector2(15.5, 1.0 + step)
	obs.tick += AICaptain.DECISION_TICKS
	return _think(d)


func test_moving_merchant_is_aimed_ahead_of_where_it_is() -> void:
	var d: Dictionary = _setup()
	var cmds: Array[Command] = _merchant_moves(d, 1.25)  # 2.5 tiles/s over 0.5 s
	var aim: TargetCommand = null
	for c: Command in cmds:
		if c is TargetCommand:
			aim = c
	assert_not_null(aim, "re-aims once the lead is known")
	if aim != null:
		var expected: float = 2.5 * SHIP_POS.distance_to(Vector2(15.5, 2.25)) \
				/ SimConstants.BALL_SPEED_TILES_PER_S
		assert_almost_eq(aim.aim_offset.y, expected, 0.001)
		assert_almost_eq(aim.aim_offset.x, 0.0, 0.001)


func test_target_is_not_resent_when_the_lead_barely_changes() -> void:
	var d: Dictionary = _setup()
	# 0.2 tiles in 0.5 s: 0.4 tiles/s times about 0.42 s of flight = 0.17 tiles,
	# below LEAD_RESEND_TILES.
	assert_eq(_count(_merchant_moves(d, 0.2), TargetCommand), 0)


func test_rival_ship_target_gets_a_lead_too() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.other_ships.append(_rival(50, Vector2(15.5, 1.0)))
	var ai: AICaptain = d["ai"]
	ai.think(obs.tick, obs)
	obs.other_ships[0]["position"] = Vector2(15.5, 2.0)  # 2 tiles/s
	obs.tick += AICaptain.DECISION_TICKS
	ai.think(obs.tick, obs)
	var option := AiOption.make(AiOption.Kind.CHASE_RIVAL, SHIP_CELL, 50, 1)
	option.aim_kind = TargetCommand.KIND_SHIP
	option.aim_id = 50
	option.aim_position = Vector2(15.5, 2.0)
	assert_gt(ai.aim_lead(obs.own_ships[0], option).y, 0.0)


## An option aiming at merchant 1 at `position`, for aim_lead.
func _merchant_option(position: Vector2) -> AiOption:
	var option := AiOption.make(AiOption.Kind.RAID_MERCHANT, SHIP_CELL, 1, 1)
	option.aim_kind = TargetCommand.KIND_MERCHANT
	option.aim_id = 1
	option.aim_position = position
	return option


func test_target_missing_for_one_decision_still_gets_a_velocity() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var ai: AICaptain = d["ai"]
	obs.merchants.append(_merchant(1, Vector2(15.5, 1.0)))
	ai.think(obs.tick, obs)
	obs.merchants.clear()
	obs.tick += AICaptain.DECISION_TICKS
	ai.think(obs.tick, obs)
	obs.merchants.append(_merchant(1, Vector2(15.5, 2.0)))  # 1 tile/s over two decisions
	obs.tick += AICaptain.DECISION_TICKS
	ai.think(obs.tick, obs)
	assert_gt(ai.aim_lead(obs.own_ships[0], _merchant_option(Vector2(15.5, 2.0))).y, 0.0)


func test_target_missing_for_two_decisions_gets_no_velocity() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var ai: AICaptain = d["ai"]
	obs.merchants.append(_merchant(1, Vector2(15.5, 1.0)))
	ai.think(obs.tick, obs)
	obs.merchants.clear()
	for i: int in 2:
		obs.tick += AICaptain.DECISION_TICKS
		ai.think(obs.tick, obs)
	obs.merchants.append(_merchant(1, Vector2(15.5, 2.0)))
	obs.tick += AICaptain.DECISION_TICKS
	ai.think(obs.tick, obs)
	assert_eq(ai.aim_lead(obs.own_ships[0], _merchant_option(Vector2(15.5, 2.0))), Vector2.ZERO)


func test_target_is_not_resent_at_the_same_velocity() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, Vector2(15.5, 2.5)))
	_think(d)
	obs.own_ships[0]["target_kind"] = TargetCommand.KIND_MERCHANT
	obs.own_ships[0]["target_id"] = 1
	var sent: Array[int] = []
	for y: float in [1.75, 1.0]:  # 1.5 tiles/s both times
		obs.merchants[0]["position"] = Vector2(15.5, y)
		obs.tick += AICaptain.DECISION_TICKS
		sent.append(_count(_think(d), TargetCommand))
	assert_eq(sent, [1, 0] as Array[int], "sent once with the lead, not again at the same lead")


func test_aim_offset_with_error_and_a_fast_target_stays_below_the_sim_limit() -> void:
	var d: Dictionary = _setup()
	var ai: AICaptain = d["ai"]
	ai.set_difficulty("easy")
	var lead: Vector2 = CombatOptions.lead_offset(Vector2.ZERO, Vector2(6, 0), Vector2(0, 50))
	for i: int in 40:
		var c: TargetCommand = ai._target(0, 1, TargetCommand.KIND_MERCHANT, 1, lead)
		assert_lt(c.aim_offset.length(), SimConstants.MAX_AIM_OFFSET_TILES)


# --- drench bounty (M3-T13b) ---

func test_bounty_raises_the_raid_value_of_a_rich_merchant() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, NEAR_TARGET, 8))
	obs.merchants.append(_rich(2, NEAR_TARGET + Vector2(0, 0.5), 8))
	(d["ai"] as AICaptain).weights = BULLY
	assert_gt(_value_of(d, 2), _value_of(d, 1))


func test_bully_prefers_the_richer_merchant() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var poor: Dictionary = _rich(1, NEAR_TARGET, 8)
	var rich: Dictionary = _rich(2, NEAR_TARGET + Vector2(0, 0.5), 16)
	poor["cargo_count"] = 6
	rich["cargo_count"] = 6
	obs.merchants.append(poor)
	obs.merchants.append(rich)
	var ai: AICaptain = d["ai"]
	ai.weights = BULLY
	assert_gt(_value_of(d, 2), _value_of(d, 1))
	assert_eq(ai.choose(obs.own_ships[0], obs, {}).target_id, 2)


func test_merchant_already_hit_twice_is_worth_more_than_a_fresh_one() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_rich(1, NEAR_TARGET, 12, 0))
	obs.merchants.append(_rich(2, NEAR_TARGET + Vector2(0, 0.5), 12, 2))
	(d["ai"] as AICaptain).weights = BULLY
	assert_gt(_value_of(d, 2), _value_of(d, 1))


func test_passer_is_a_valid_raid_target() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_rich(1, NEAR_TARGET, 12, 0, Merchant.Role.PASSER))
	assert_has(_kinds(d, BULLY), AiOption.Kind.RAID_MERCHANT)


func test_trader_never_raids_even_a_rich_merchant() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_rich(1, NEAR_TARGET, 16, 2))
	assert_does_not_have(_kinds(d, TRADER), AiOption.Kind.RAID_MERCHANT)


func test_bounty_value_rounds_down_and_scales_with_hits() -> void:
	assert_almost_eq(CombatOptions.bounty_value(_rich(1, NEAR_TARGET, 9, 2)), 4.0, 0.0001)
	assert_almost_eq(CombatOptions.bounty_value(_rich(1, NEAR_TARGET, 9, 0)), 4.0 / 3.0, 0.0001)


func test_bounty_value_is_zero_without_starting_cargo() -> void:
	assert_eq(CombatOptions.bounty_value(_merchant(1, NEAR_TARGET, 5)), 0.0)


func test_observation_reports_merchant_bounty_fields() -> void:
	var d: Dictionary = _setup()
	var s: VoyageState = SimHelpers.quiet(Voyage.create(SimHelpers.map(SimHelpers.empty_sea(40, 3),
			[Vector2i(0, 1), Vector2i(39, 1)] as Array[Vector2i]), SEED, 120.0, [SLOOP, SLOOP] as Array[int])).get_state()
	var m := Merchant.new()
	m.id = 1
	m.position = s.ships[0].position
	m.starting_cargo = 9
	m.hits = 1
	m.role = Merchant.Role.PASSER
	s.merchants.append(m)
	var o: Observation = Observation.build(s, s.captains[0].id)
	assert_eq(o.merchants[0]["starting_cargo"], 9)
	assert_eq(o.merchants[0]["hits"], 1)
	assert_eq(o.merchants[0]["role"], Merchant.Role.PASSER)
