extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 11
const W: Dictionary = Personality.DEFAULT
const HARBOUR_DOCK: Vector2i = Vector2i(5, 1)


## One captain at (0,1) on a 30x3 sea with no loot; tests add targets and extra
## ship views to the observation.
func _setup(duration: float = 120.0) -> Dictionary:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3),
			[Vector2i(0, 1)] as Array[Vector2i])
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, duration, [SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var ai := AICaptain.new(s.captains[0].id, s.captains[0].slot, SEED, AiPath.new(m))
	var obs: Observation = Observation.build(s, s.captains[0].id)
	obs.tick = obs.tick - obs.tick % AICaptain.DECISION_TICKS + obs.slot % AICaptain.DECISION_TICKS
	return {"ai": ai, "obs": obs}


## Makes the fleet `n` ships, all at `cell`, stopped, ids 100, 101, ...
func _fleet(obs: Observation, n: int, cell: Vector2i = Vector2i(0, 1)) -> void:
	var first: Dictionary = obs.own_ships[0]
	obs.own_ships.clear()
	for i: int in n:
		var view: Dictionary = first.duplicate(true)
		view["id"] = 100 + i
		view["cell"] = cell
		view["position"] = Vector2(cell) + Vector2(0.5, 0.5)
		view["stopped"] = true
		obs.own_ships.append(view)


func _crate(id: int, cell: Vector2i) -> Dictionary:
	return {"id": id, "tile": cell, "landing": cell, "kind": "fish", "present": true}


func _harbour_claim(obs: Observation, island_id: int = 1, owner: int = -2,
		dock: Vector2i = HARBOUR_DOCK) -> void:
	obs.claims.append({"island_id": island_id, "owner": obs.captain_id if owner == -2 else owner,
		"dock": dock, "harbour": true})


## A buy-ready setup: one ship with `purse` stopped on a held harbour dock.
func _buy_setup(purse: int = 10, fleet: int = 1) -> Dictionary:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, fleet, HARBOUR_DOCK)
	obs.own_ships[0]["purse"] = purse
	_harbour_claim(obs)
	return d


func _think(d: Dictionary) -> Array[Command]:
	return (d["ai"] as AICaptain).think((d["obs"] as Observation).tick, d["obs"])


func _buys(cmds: Array[Command]) -> int:
	var n: int = 0
	for c: Command in cmds:
		if c is BuyShipCommand:
			n += 1
	return n


func _dicts(cmds: Array[Command]) -> Array:
	var out: Array = []
	for c: Command in cmds:
		out.append(c.to_dict())
	return out


# --- no duplicate targets ---

func test_three_ships_and_two_targets_get_two_different_targets() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, 3)
	obs.crates.append(_crate(1, Vector2i(5, 1)))
	obs.crates.append(_crate(2, Vector2i(8, 1)))
	var cmds: Array[Command] = _think(d)
	assert_eq(cmds.size(), 2, "the third ship has nothing left")
	assert_ne((cmds[0] as SailToCommand).target, (cmds[1] as SailToCommand).target)
	assert_ne((cmds[0] as ShipCommand).ship_id, (cmds[1] as ShipCommand).ship_id)


func test_three_ships_and_one_target_send_only_one_ship() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, 3)
	obs.crates.append(_crate(1, Vector2i(5, 1)))
	var cmds: Array[Command] = _think(d)
	assert_eq(cmds.size(), 1)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(5, 1))


func test_planner_gives_a_contested_target_to_the_highest_scorer() -> void:
	var low: AiOption = AiOption.make(AiOption.Kind.CRATE, Vector2i(5, 1), 1, 100)
	low.score = 1.0
	var high: AiOption = AiOption.make(AiOption.Kind.CRATE, Vector2i(5, 1), 1, 101)
	high.score = 2.0
	var other: AiOption = AiOption.make(AiOption.Kind.CRATE, Vector2i(9, 1), 2, 100)
	other.score = 0.5
	var plan: Dictionary = FleetPlanner.assign({100: [low, other], 101: [high]})
	assert_eq(plan[101], high)
	assert_eq(plan[100], other, "the loser falls back to its next option")


func test_planner_respects_reserved_targets() -> void:
	var o: AiOption = AiOption.make(AiOption.Kind.CRATE, Vector2i(5, 1), 1, 100)
	var plan: Dictionary = FleetPlanner.assign({100: [o]}, {"crate:1": true})
	assert_false(plan.has(100))


func test_drenched_ship_keeps_its_target_reserved_from_siblings() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, 2)
	obs.crates.append(_crate(1, Vector2i(5, 1)))
	var ai: AICaptain = d["ai"]
	assert_eq(ai.think(obs.tick, obs).size(), 1, "ship 100 takes the crate")
	obs.own_ships[0]["drenched"] = true
	obs.tick += AICaptain.DECISION_TICKS
	assert_eq(ai.think(obs.tick, obs).size(), 0, "ship 101 may not take it")


# --- own bank trips ---

func test_each_ship_with_cargo_gets_its_own_bank_trip() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, 3, Vector2i(10, 1))
	for view: Dictionary in obs.own_ships:
		view["cargo"] = ["wood"]
	var cmds: Array[Command] = _think(d)
	assert_eq(cmds.size(), 3)
	for c: Command in cmds:
		assert_eq((c as SailToCommand).target, obs.home_dock)


# --- buying ---

func test_ship_with_price_on_a_held_harbour_dock_buys() -> void:
	var cmds: Array[Command] = _think(_buy_setup(FleetRules.SHIP_PRICE))
	assert_eq(_buys(cmds), 1)
	assert_eq((cmds[0] as ShipCommand).ship_id, 100)


func test_purse_one_below_the_price_does_not_buy() -> void:
	assert_eq(_buys(_think(_buy_setup(FleetRules.SHIP_PRICE - 1))), 0)


func test_fleet_of_two_buys_and_fleet_of_three_does_not() -> void:
	assert_eq(_buys(_think(_buy_setup(10, 2))), 1)
	assert_eq(_buys(_think(_buy_setup(10, 3))), 0)


func test_no_buy_at_the_home_dock() -> void:
	var d: Dictionary = _buy_setup()
	var obs: Observation = d["obs"]
	obs.claims.clear()
	_harbour_claim(obs, 1, -2, obs.home_dock)
	obs.own_ships[0]["cell"] = obs.home_dock
	assert_eq(_buys(_think(d)), 0)


func test_no_buy_without_a_held_harbour() -> void:
	var d: Dictionary = _buy_setup()
	(d["obs"] as Observation).claims[0]["owner"] = -1
	assert_eq(_buys(_think(d)), 0)


func test_no_buy_when_stopped_elsewhere_or_still_moving() -> void:
	var d: Dictionary = _buy_setup()
	(d["obs"] as Observation).own_ships[0]["cell"] = HARBOUR_DOCK + Vector2i(1, 0)
	assert_eq(_buys(_think(d)), 0)
	d = _buy_setup()
	(d["obs"] as Observation).own_ships[0]["stopped"] = false
	assert_eq(_buys(_think(d)), 0)


func test_no_buy_while_drenched() -> void:
	var d: Dictionary = _buy_setup()
	(d["obs"] as Observation).own_ships[0]["drenched"] = true
	assert_eq(_buys(_think(d)), 0)


func test_no_buy_late_in_the_voyage() -> void:
	var d: Dictionary = _buy_setup()
	var obs: Observation = d["obs"]
	# fleet 1: urge = 2/3 * left fraction; 0.25 is crossed at 0.375 left.
	obs.tick = int(float(obs.duration_ticks) * 0.7)
	obs.tick = obs.tick - obs.tick % AICaptain.DECISION_TICKS \
			+ obs.slot % AICaptain.DECISION_TICKS
	assert_eq(_buys(_think(d)), 0)
	var early: Dictionary = _buy_setup()
	var eobs: Observation = early["obs"]
	eobs.tick = int(float(eobs.duration_ticks) * 0.5)
	eobs.tick = eobs.tick - eobs.tick % AICaptain.DECISION_TICKS \
			+ eobs.slot % AICaptain.DECISION_TICKS
	assert_eq(_buys(_think(early)), 1)


func test_at_most_one_buy_per_decision() -> void:
	var d: Dictionary = _buy_setup(10, 2)
	var obs: Observation = d["obs"]
	obs.own_ships[1]["purse"] = 10
	assert_eq(_buys(_think(d)), 1)


func test_buy_urge_formula() -> void:
	assert_almost_eq(FleetPlanner.buy_urge(1, 1.0, W), 2.0 / 3.0, 0.0001)
	assert_almost_eq(FleetPlanner.buy_urge(3, 1.0, W), 0.0, 0.0001)
	assert_almost_eq(FleetPlanner.buy_urge(1, 0.5, {"expansion": 1.5}), 0.5, 0.0001)


func test_expansion_weight_changes_when_the_first_buy_happens() -> void:
	var d: Dictionary = _buy_setup()
	var obs: Observation = d["obs"]
	obs.tick = int(float(obs.duration_ticks) * 0.6)  # left fraction ~0.4: urge 0.267 at 1.0
	var low: Dictionary = {"expansion": 0.5}
	var high: Dictionary = {"expansion": 1.5}
	assert_eq(FleetPlanner.buyer(obs, low), -1)
	assert_eq(FleetPlanner.buyer(obs, high), 100)
	var ai: AICaptain = d["ai"]
	ai.weights = high
	obs.tick = obs.tick - obs.tick % AICaptain.DECISION_TICKS \
			+ obs.slot % AICaptain.DECISION_TICKS
	assert_eq(_buys(ai.think(obs.tick, obs)), 1)
	ai.weights = low
	assert_eq(_buys(ai.think(obs.tick + AICaptain.DECISION_TICKS, obs)), 0)


func test_expansion_weights_cover_the_five_personalities() -> void:
	assert_eq(Personality.NAMES.size(), 5)
	assert_gt(Personality.by_name("trader")["expansion"], Personality.by_name("bully")["expansion"])


# --- BUY_SHIP option and saving the purse (M3-T19) ---

## One ship at sea (cell (15,1)) carrying `purse`, a held harbour at HARBOUR_DOCK.
func _saver(purse: int = FleetRules.SHIP_PRICE, fleet: int = 1) -> Dictionary:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, fleet, Vector2i(15, 1))
	obs.own_ships[0]["purse"] = purse
	_harbour_claim(obs)
	return d


func _kinds(d: Dictionary, ship_index: int = 0, taken: Dictionary = {}) -> Array:
	var obs: Observation = d["obs"]
	var out: Array = []
	for o: AiOption in (d["ai"] as AICaptain).build_options(obs.own_ships[ship_index], obs, taken):
		out.append(o.kind)
	return out


func _buy_of(d: Dictionary) -> AiOption:
	var obs: Observation = d["obs"]
	for o: AiOption in (d["ai"] as AICaptain).build_options(obs.own_ships[0], obs, {}):
		if o.kind == AiOption.Kind.BUY_SHIP:
			return o
	return null


func test_ship_carrying_the_price_sails_to_the_held_harbour_to_buy() -> void:
	var d: Dictionary = _saver()
	var best: AiOption = (d["ai"] as AICaptain).choose(
			(d["obs"] as Observation).own_ships[0], d["obs"], {})
	assert_eq(best.kind, AiOption.Kind.BUY_SHIP)
	assert_eq(best.cell, HARBOUR_DOCK)
	assert_eq(best.target_id, 1)
	assert_almost_eq(best.value, FleetPlanner.SHIP_VALUE, 0.0001)
	var cmds: Array[Command] = _think(d)
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is SailToCommand)
	assert_eq((cmds[0] as SailToCommand).target, HARBOUR_DOCK)


func test_buy_option_beats_banking_a_full_hold() -> void:
	var d: Dictionary = _saver()
	(d["obs"] as Observation).own_ships[0]["cargo"] = ["fish", "fish", "fish"]
	assert_true(_kinds(d).has(AiOption.Kind.BANK))
	var best: AiOption = (d["ai"] as AICaptain).choose(
			(d["obs"] as Observation).own_ships[0], d["obs"], {})
	assert_eq(best.kind, AiOption.Kind.BUY_SHIP)


func test_buy_option_value_scales_with_the_expansion_weight() -> void:
	var d: Dictionary = _saver()
	(d["ai"] as AICaptain).weights = {"expansion": 1.5}
	assert_almost_eq(_buy_of(d).value, FleetPlanner.SHIP_VALUE * 1.5, 0.0001)


func test_no_buy_option_one_gold_below_the_price() -> void:
	assert_not_null(_buy_of(_saver(FleetRules.SHIP_PRICE)))
	assert_null(_buy_of(_saver(FleetRules.SHIP_PRICE - 1)))


func test_no_buy_option_without_a_held_harbour() -> void:
	var d: Dictionary = _saver()
	(d["obs"] as Observation).claims[0]["owner"] = -1
	assert_null(_buy_of(d))


func test_no_buy_option_for_a_harbour_on_the_home_dock() -> void:
	var d: Dictionary = _saver()
	var obs: Observation = d["obs"]
	obs.claims.clear()
	_harbour_claim(obs, 1, -2, obs.home_dock)
	assert_null(_buy_of(d))


func test_no_buy_option_when_the_fleet_is_full() -> void:
	assert_not_null(_buy_of(_saver(10, 2)))
	assert_null(_buy_of(_saver(10, 3)))


func test_no_buy_option_when_the_urge_is_below_the_threshold() -> void:
	var d: Dictionary = _saver()
	(d["ai"] as AICaptain).weights = {"expansion": 0.37}  # urge 0.247 at the start
	assert_null(_buy_of(d))
	(d["ai"] as AICaptain).weights = {"expansion": 0.38}  # urge 0.253
	assert_not_null(_buy_of(d))


func test_urge_exactly_at_the_threshold_does_not_buy() -> void:
	# M3-T18 probe: changing `<=` to `<` on the threshold survived. The weight is
	# derived so that the urge equals the threshold exactly (asserted below).
	var d: Dictionary = _saver()
	var obs: Observation = d["obs"]
	var left: float = float(obs.duration_ticks - obs.tick) / float(obs.duration_ticks)
	var base: float = FleetPlanner.buy_urge(1, left, {"expansion": 1.0})
	var w: float = FleetPlanner.BUY_URGE_THRESHOLD / base
	assert_eq(FleetPlanner.buy_urge(1, left, {"expansion": w}), FleetPlanner.BUY_URGE_THRESHOLD,
		"test setup: the urge equals the threshold exactly")
	(d["ai"] as AICaptain).weights = {"expansion": w}
	assert_null(_buy_of(d))
	assert_false(FleetPlanner.wants_ship(obs, {"expansion": w}))


func test_only_one_ship_heads_out_to_buy() -> void:
	var d: Dictionary = _saver(10, 2)
	var obs: Observation = d["obs"]
	obs.own_ships[1]["purse"] = 10
	var buying: int = 0
	for c: Command in _think(d):
		if c is SailToCommand and (c as SailToCommand).target == HARBOUR_DOCK:
			buying += 1
	assert_eq(buying, 1)
	assert_false(_kinds(d, 0, {"buy": true}).has(AiOption.Kind.BUY_SHIP),
			"a sibling already heads out to buy")


func test_buy_ship_is_not_a_combat_option() -> void:
	assert_false(AiOption.make(AiOption.Kind.BUY_SHIP, Vector2i.ZERO).is_combat())
	assert_true(AiOption.make(AiOption.Kind.RAID_MERCHANT, Vector2i.ZERO).is_combat())
	assert_eq(AiOption.make(AiOption.Kind.BUY_SHIP, Vector2i.ZERO, 1).target_key(), "buy")


func test_purse_is_not_banked_while_saving_for_a_ship() -> void:
	var d: Dictionary = _saver(5)
	assert_false(_kinds(d).has(AiOption.Kind.BANK), "saving: the purse stays on board")
	(d["obs"] as Observation).claims[0]["owner"] = -1  # nothing to buy: bank it
	assert_true(_kinds(d).has(AiOption.Kind.BANK))


func test_saving_ship_on_the_home_dock_leaves_once_its_cargo_is_unloaded() -> void:
	var d: Dictionary = _saver(5)
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cell"] = obs.home_dock
	obs.crates.append(_crate(1, Vector2i(8, 1)))
	obs.own_ships[0]["cargo"] = ["fish"]
	assert_true(_kinds(d).has(AiOption.Kind.BANK), "still unloading cargo")
	obs.own_ships[0]["cargo"] = []
	assert_false(_kinds(d).has(AiOption.Kind.BANK))
	var cmds: Array[Command] = _think(d)
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is SailToCommand, "sails off before the purse is unloaded")


func test_forced_bank_still_takes_a_saved_purse_home() -> void:
	var d: Dictionary = _saver(5)
	var obs: Observation = d["obs"]
	obs.tick = obs.duration_ticks - 20 * 12  # 12 s left: 15 tiles plus 10 s does not fit
	var options: Array[AiOption] = (d["ai"] as AICaptain).build_options(obs.own_ships[0], obs, {})
	assert_eq(options.size(), 1)
	assert_eq(options[0].kind, AiOption.Kind.BANK)
	assert_almost_eq(options[0].value, 5.0, 0.0001, "the forced bank counts the saved purse")
	assert_eq(options[0].score, OptionScorer.FORCED_BANK_SCORE)


func test_saver_is_the_ship_with_the_largest_purse_lowest_id_on_ties() -> void:
	var d: Dictionary = _saver(4, 2)
	var obs: Observation = d["obs"]
	obs.own_ships[1]["purse"] = 5
	assert_eq(FleetPlanner.saver(obs), 101)
	obs.own_ships[1]["purse"] = 4
	assert_eq(FleetPlanner.saver(obs), 100, "tie: lower id")
	obs.own_ships[0]["purse"] = 0
	obs.own_ships[1]["purse"] = 0
	assert_eq(FleetPlanner.saver(obs), -1, "no gold on board")


func test_only_the_richest_ship_keeps_its_purse_the_others_bank_it() -> void:
	var d: Dictionary = _saver(5, 2)
	var obs: Observation = d["obs"]
	obs.own_ships[1]["purse"] = 4
	assert_false(_kinds(d, 0).has(AiOption.Kind.BANK), "5 gold: kept for the ship")
	assert_true(_kinds(d, 1).has(AiOption.Kind.BANK), "4 gold: banked as usual")


# --- end to end: buying and keeping the purse with a real AiVoyage (M3-T19) ---

## One AI captain (`personality`, normal) at (0,1) on a 30x3 sea holding the
## harbour island 1 (dock HARBOUR_DOCK), merchants off.
func _ai_voyage(personality: String, crates: Array[Vector2i] = [] as Array[Vector2i]) -> AiVoyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3),
			[Vector2i(0, 1)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 0), HARBOUR_DOCK)] as Array[IslandSite]
	m.crate_points = crates
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	s.get_claim(1).owner = s.captains[0].id
	s.get_claim(1).next_income_tick = 1000000  # no island income in banked gold
	return AiVoyage.around(v, [VoyageSetup.ai(personality, Difficulty.NORMAL)] as Array[Dictionary],
			SEED)


func test_ai_captain_sails_to_its_harbour_and_buys_a_ship() -> void:
	var av: AiVoyage = _ai_voyage("trader")
	var s: VoyageState = av.voyage.get_state()
	var captain_id: int = s.captains[0].id
	var ship: Ship = s.ships_of(captain_id)[0]
	ship.purse = FleetRules.SHIP_PRICE
	var bought: Array[GameEvent] = []
	for i: int in 600:
		av.step()
		bought.append_array(SimHelpers.of_type(av.voyage.drain_events(),
				ShipPurchase.EVENT_SHIP_BOUGHT))
		if not bought.is_empty():
			break
	assert_eq(bought.size(), 1, "the AI bought a ship")
	if not bought.is_empty():
		assert_eq(bought[0].data["captain_id"], captain_id)
		assert_eq(bought[0].data["buyer_ship_id"], ship.id)
	assert_eq(s.ships_of(captain_id).size(), 2)
	assert_eq(av.refused_ai_commands, 0)


## The dock-leave trick below needs a decision between the last cargo item and
## the purse: BankingSystem unloads one item per ITEM_TICKS and the AI decides
## every DECISION_TICKS, and AI commands run before BankingSystem in a tick
## (AiVoyage.step, then Voyage.step: commands, ..., banking). If decisions were
## rarer than items, a saving ship could not leave before its purse is banked.
func test_ai_decides_at_least_once_per_banked_item() -> void:
	assert_true(AICaptain.DECISION_TICKS <= BankingSystem.ITEM_TICKS)


func test_saving_ship_banks_its_cargo_and_leaves_the_dock_with_its_purse() -> void:
	var av: AiVoyage = _ai_voyage("trader", [Vector2i(20, 1)] as Array[Vector2i])
	var s: VoyageState = av.voyage.get_state()
	var captain: Captain = s.captains[0]
	var ship: Ship = s.ships_of(captain.id)[0]
	ship.cargo.assign(["fish", "wood"])
	ship.purse = 5  # below the price: kept, not spent
	for i: int in 80:
		av.step()
	assert_eq(ship.cargo.size(), 0, "cargo banked")
	assert_eq(captain.banked_fish + captain.banked_wood, 2)
	assert_eq(ship.purse, 5, "purse kept on board")
	assert_eq(captain.banked_gold, 0)
	assert_ne(ship.cell(), captain.home_dock, "it sailed off")


# --- claim bonus ---

func _claim_option_value(obs: Observation, d: Dictionary) -> float:
	var ai: AICaptain = d["ai"]
	for o: AiOption in ai.build_options(obs.own_ships[0], obs, {}):
		if o.kind == AiOption.Kind.CLAIM_ISLAND and o.target_id == 6:
			return o.value
	return -1.0


func test_claim_bonus_only_when_no_harbour_is_held() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.claims.append({"island_id": 6, "owner": -1, "dock": Vector2i(7, 1), "harbour": true})
	var with_bonus: float = _claim_option_value(obs, d)
	_harbour_claim(obs, 2, -2, Vector2i(20, 1))
	var without: float = _claim_option_value(obs, d)
	assert_almost_eq(with_bonus - without, OptionScorer.EXPANSION_BONUS, 0.0001)


func test_claim_bonus_stops_when_the_fleet_is_full() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.claims.append({"island_id": 6, "owner": -1, "dock": Vector2i(7, 1), "harbour": true})
	var one: float = _claim_option_value(obs, d)
	_fleet(obs, 3)
	assert_almost_eq(one - _claim_option_value(obs, d), OptionScorer.EXPANSION_BONUS, 0.0001)


func test_claim_bonus_scales_with_the_expansion_weight() -> void:
	assert_almost_eq(OptionScorer.claim_value(10.0, 100.0, {"expansion": 2.0}),
			OptionScorer.EXPANSION_BONUS * 2.0, 0.0001)
	assert_eq(OptionScorer.claim_value(10.0, 100.0, {"expansion": 2.0}, false), 0.0)


# --- determinism ---

func _run_three_ship_captain() -> Array:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, 3, Vector2i(3, 1))
	obs.crates.append(_crate(1, Vector2i(5, 1)))
	obs.crates.append(_crate(2, Vector2i(8, 1)))
	obs.crates.append(_crate(3, Vector2i(8, 2)))
	obs.claims.append({"island_id": 6, "owner": -1, "dock": Vector2i(12, 1), "harbour": true})
	var ai: AICaptain = d["ai"]
	var out: Array = []
	for i: int in 5:
		out.append(_dicts(ai.think(obs.tick, obs)))
		obs.tick += AICaptain.DECISION_TICKS
	return out


func test_three_ship_captain_is_deterministic() -> void:
	var a: Array = _run_three_ship_captain()
	assert_false((a[0] as Array).is_empty())
	assert_eq(a, _run_three_ship_captain())


# --- end to end with a real VoyageState ---

func test_ai_buy_is_accepted_by_the_sim_end_to_end() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3),
			[Vector2i(0, 1)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 0), HARBOUR_DOCK)] as Array[IslandSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var captain: Captain = s.captains[0]
	s.get_claim(1).owner = captain.id
	var ship: Ship = s.ships_of(captain.id)[0]
	ship.position = Vector2(HARBOUR_DOCK) + Vector2(0.5, 0.5)
	ship.purse = FleetRules.SHIP_PRICE
	var ai := AICaptain.new(captain.id, captain.slot, SEED, AiPath.new(m))
	var obs: Observation = Observation.build(s, captain.id)
	obs.tick = obs.tick - obs.tick % AICaptain.DECISION_TICKS \
			+ captain.slot % AICaptain.DECISION_TICKS
	assert_eq(ShipPurchase.can_buy(s, ship.id), "")
	var cmds: Array[Command] = ai.think(obs.tick, obs)
	assert_eq(_buys(cmds), 1)
	for c: Command in cmds:
		if c is BuyShipCommand:
			assert_eq((c as BuyShipCommand).ship_id, ship.id)
		assert_true(v.submit(c))
	SimHelpers.step_n(v, AICaptain.DECISION_TICKS + 2)
	assert_eq(s.ships_of(captain.id).size(), 2)
	assert_eq(ship.purse, 0)


# --- review fixes (M3-T19) ---

func test_saver_keeps_the_purse_out_of_the_minimum_load() -> void:
	var d: Dictionary = _saver(5)
	var obs: Observation = d["obs"]
	obs.crates.append(_crate(1, Vector2i(20, 1)))  # another option, so no fallback BANK
	obs.own_ships[0]["cargo"] = ["fish"]
	assert_false(_kinds(d).has(AiOption.Kind.BANK), "1 cargo item is below the minimum load")
	obs.own_ships[0]["cargo"] = ["fish", "fish", "fish"]
	var bank: AiOption = null
	for o: AiOption in (d["ai"] as AICaptain).build_options(obs.own_ships[0], obs, {}):
		if o.kind == AiOption.Kind.BANK:
			bank = o
	assert_not_null(bank)
	if bank != null:
		assert_almost_eq(bank.value, 3.0, 0.0001, "cargo only: the kept purse is not banked")


func test_loaded_ship_that_loses_the_only_target_to_a_sibling_banks_instead_of_idling() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_fleet(obs, 2, Vector2i(15, 1))
	obs.own_ships[1]["cell"] = Vector2i(18, 1)  # 101 is nearer the crate: it wins it
	obs.own_ships[0]["cell"] = Vector2i(14, 1)
	obs.own_ships[0]["cargo"] = ["fish"]  # below the minimum load: BANK held back
	obs.crates.append(_crate(1, Vector2i(20, 1)))
	var cmds: Array[Command] = _think(d)
	var home_bound: int = 0
	for c: Command in cmds:
		if c is SailToCommand and (c as SailToCommand).target == obs.home_dock:
			home_bound += 1
			assert_eq((c as ShipCommand).ship_id, 100)
	assert_eq(home_bound, 1, "the loaded ship banks, the empty one takes the crate")


## Two held harbours at `a` and `b` (claim order a, b); ship at (15,1).
func _two_harbours(a: Vector2i, b: Vector2i) -> Dictionary:
	var d: Dictionary = _saver()
	var obs: Observation = d["obs"]
	obs.claims.clear()
	_harbour_claim(obs, 1, -2, a)
	_harbour_claim(obs, 2, -2, b)
	return d


func test_buy_ship_picks_the_nearer_harbour_dock_not_the_first_claimed() -> void:
	var d: Dictionary = _two_harbours(Vector2i(5, 1), Vector2i(12, 1))
	var buy: AiOption = _buy_of(d)
	assert_eq(buy.cell, Vector2i(12, 1))
	assert_eq(buy.target_id, 2)


func test_buy_ship_skips_an_unreachable_harbour_dock() -> void:
	var d: Dictionary = _two_harbours(Vector2i(12, 1), Vector2i(5, 1))
	var obs: Observation = d["obs"]
	obs.claims[0]["dock"] = Vector2i(12, 50)  # off the map: no path
	var buy: AiOption = _buy_of(d)
	assert_not_null(buy)
	if buy != null:
		assert_eq(buy.cell, Vector2i(5, 1))
	obs.claims[1]["dock"] = Vector2i(5, 50)
	assert_null(_buy_of(d), "no reachable dock: no BUY_SHIP")
