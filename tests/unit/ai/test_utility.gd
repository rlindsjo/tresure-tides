extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 11
const W: Dictionary = Personality.DEFAULT


## One captain at (0,1) on a 30x3 sea with no loot; tests add targets to the observation.
func _setup(duration: float = 120.0) -> Dictionary:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3),
			[Vector2i(0, 1)] as Array[Vector2i])
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, duration, [SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var ai := AICaptain.new(s.captains[0].id, s.captains[0].slot, SEED, AiPath.new(m))
	return {"voyage": v, "ai": ai, "obs": Observation.build(s, s.captains[0].id)}


func _crate(id: int, cell: Vector2i) -> Dictionary:
	return {"id": id, "tile": cell, "landing": cell, "kind": "fish", "present": true}


func _inputs(kind: int = AiOption.Kind.CRATE) -> Dictionary:
	return {"kind": kind, "value": 1.0, "distance": 0.0, "risk": 0.0, "carried_value": 0.0,
		"cargo_fill": 0.0, "time_left_s": 100.0, "total_s": 100.0, "forced": false}


func _view(d: Dictionary) -> Dictionary:
	return (d["obs"] as Observation).own_ships[0]


func _choose(d: Dictionary) -> AiOption:
	return (d["ai"] as AICaptain).choose(_view(d), d["obs"], {})


# --- scorer terms ---

func test_value_term_rises_with_value() -> void:
	assert_gt(OptionScorer.value_term(5.0, 4.0, W), OptionScorer.value_term(1.0, 4.0, W))


func test_distance_term_lowers_the_score() -> void:
	assert_lt(OptionScorer.value_term(1.0, 10.0, W), OptionScorer.value_term(1.0, 2.0, W))
	assert_almost_eq(OptionScorer.value_term(1.0, 0.0, W), 1.0, 0.0001)


func test_risk_term_lowers_the_score_and_scales_with_carried_value() -> void:
	assert_eq(OptionScorer.risk_term(0.0, 5.0, W), 0.0)
	assert_gt(OptionScorer.risk_term(1.0, 5.0, W), OptionScorer.risk_term(0.5, 5.0, W))
	assert_gt(OptionScorer.risk_term(1.0, 5.0, W), OptionScorer.risk_term(1.0, 1.0, W))


func test_risk_from_rivals_is_capped_at_one() -> void:
	assert_eq(OptionScorer.risk_from_rivals(0), 0.0)
	assert_eq(OptionScorer.risk_from_rivals(10), 1.0)


func test_bank_urgency_rises_with_cargo_and_with_low_time() -> void:
	var base: float = OptionScorer.bank_urgency_term(0.2, 90.0, 100.0, W)
	assert_gt(OptionScorer.bank_urgency_term(0.9, 90.0, 100.0, W), base)
	assert_gt(OptionScorer.bank_urgency_term(0.2, 10.0, 100.0, W), base)


func test_forced_bank_check_uses_travel_time_plus_ten_seconds() -> void:
	# 20 tiles at speed 2 = 10 s; + 10 s margin.
	assert_true(OptionScorer.forced_bank(20.0, 2.0, 19.9))
	assert_false(OptionScorer.forced_bank(20.0, 2.0, 20.1))


func test_forced_bank_is_false_at_exactly_the_limit() -> void:
	assert_false(OptionScorer.forced_bank(20.0, 2.0, 20.0))


func test_wreck_value_counts_gold_items_that_fit_and_map_piece() -> void:
	assert_eq(OptionScorer.wreck_value(4, 3, 2, false), 6.0)
	assert_eq(OptionScorer.wreck_value(0, 3, 0, false), 0.0)
	assert_eq(OptionScorer.wreck_value(0, 0, 3, true), OptionScorer.MAP_PIECE_VALUE)


func test_claim_value_is_income_over_time_left_plus_expansion_bonus() -> void:
	var held: float = 100.0 - 10.0 - OptionScorer.CLAIM_WORK_S
	var expect: float = floorf(held / OptionScorer.INCOME_PERIOD_S) + OptionScorer.EXPANSION_BONUS
	assert_eq(OptionScorer.claim_value(100.0, 10.0, W), expect)
	assert_eq(OptionScorer.claim_value(1.0, 10.0, W), OptionScorer.EXPANSION_BONUS)


func test_score_of_a_forced_bank_beats_any_other_score() -> void:
	var forced: Dictionary = _inputs(AiOption.Kind.BANK)
	forced["forced"] = true
	assert_gt(OptionScorer.score(forced, W), OptionScorer.score(_inputs(), W) + 100.0)


func test_personality_weights_are_clamped_to_zero_to_two() -> void:
	assert_eq(Personality.weight({"value": 5.0}, "value"), 2.0)
	assert_eq(Personality.weight({"value": -1.0}, "value"), 0.0)
	assert_eq(Personality.weight({}, "value"), 1.0)
	for n: String in Personality.WEIGHT_NAMES:
		assert_eq(Personality.weight(Personality.DEFAULT, n), 0.0 if n == "explore" else 1.0, n)


# --- option kinds from a crafted observation ---

func test_crate_option_is_produced() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).crates.append(_crate(4, Vector2i(5, 1)))
	var o: AiOption = _choose(d)
	assert_eq(o.kind, AiOption.Kind.CRATE)
	assert_eq(o.target_id, 4)
	assert_eq(o.cell, Vector2i(5, 1))
	assert_gt(o.score, 0.0)


func test_wreck_option_is_produced() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).wrecks.append({"id": 2, "tile": Vector2i(6, 1),
		"landing": Vector2i(6, 1), "cargo": [], "gold": 5, "map_piece": false})
	var o: AiOption = _choose(d)
	assert_eq(o.kind, AiOption.Kind.WRECK)
	assert_eq(o.value, 5.0)


func test_treasure_option_sails_to_the_access_cell() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).treasure.append({"id": 3, "tile": Vector2i(8, 0),
		"access": Vector2i(8, 1), "walk_tiles": 1})
	var o: AiOption = _choose(d)
	assert_eq(o.kind, AiOption.Kind.TREASURE)
	assert_eq(o.cell, Vector2i(8, 1))


func test_claim_option_for_unclaimed_and_rival_islands_but_not_own() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var cid: int = obs.captain_id
	obs.claims.append({"island_id": 1, "owner": cid, "dock": Vector2i(5, 1)})
	assert_eq(_choose(d).kind, AiOption.Kind.IDLE, "own island is no option")
	obs.claims.append({"island_id": 2, "owner": 99, "dock": Vector2i(7, 1)})
	var o: AiOption = _choose(d)
	assert_eq(o.kind, AiOption.Kind.CLAIM_ISLAND)
	assert_eq(o.target_id, 2)
	obs.claims[1]["owner"] = -1
	assert_eq(_choose(d).kind, AiOption.Kind.CLAIM_ISLAND)


func test_bank_option_is_produced_when_carrying() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cargo"] = ["fish"]
	obs.own_ships[0]["cell"] = Vector2i(6, 1)
	var o: AiOption = _choose(d)
	assert_eq(o.kind, AiOption.Kind.BANK)
	assert_eq(o.cell, obs.home_dock)


func test_unreachable_target_is_skipped() -> void:
	var m: SeaMap = SimHelpers.map(["....#....", "....#....", "....#...."],
			[Vector2i(0, 1)] as Array[Vector2i])
	var v: Voyage = Voyage.create(m, SEED, 60.0, [SLOOP] as Array[int])
	var s: VoyageState = v.get_state()
	var ai := AICaptain.new(s.captains[0].id, 0, SEED, AiPath.new(m))
	var obs: Observation = Observation.build(s, s.captains[0].id)
	obs.crates.append(_crate(1, Vector2i(7, 1)))
	assert_eq(ai.choose(obs.own_ships[0], obs, {}).kind, AiOption.Kind.IDLE)


func test_target_taken_by_a_sibling_is_skipped() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).crates.append(_crate(4, Vector2i(5, 1)))
	var o: AiOption = (d["ai"] as AICaptain).choose(_view(d), d["obs"], {"crate:4": true})
	assert_eq(o.kind, AiOption.Kind.IDLE)


# --- tie-break, forced bank, determinism, weights ---

func test_tie_break_prefers_lower_kind_then_target_id_then_ship_id() -> void:
	var crate: AiOption = AiOption.make(AiOption.Kind.CRATE, Vector2i.ZERO, 5, 1)
	var wreck: AiOption = AiOption.make(AiOption.Kind.WRECK, Vector2i.ZERO, 1, 1)
	assert_true(AiOption.better(crate, wreck))
	assert_false(AiOption.better(wreck, crate))
	var low: AiOption = AiOption.make(AiOption.Kind.CRATE, Vector2i.ZERO, 2, 9)
	assert_true(AiOption.better(low, crate))
	var s1: AiOption = AiOption.make(AiOption.Kind.CRATE, Vector2i.ZERO, 2, 1)
	assert_true(AiOption.better(s1, low))
	var high: AiOption = AiOption.make(AiOption.Kind.WRECK, Vector2i.ZERO, 0, 0)
	high.score = 1.0
	assert_true(AiOption.better(high, crate), "score first")


func test_equal_crates_choose_the_lower_id_without_drawing_rng() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.crates.append(_crate(8, Vector2i(5, 0)))
	obs.crates.append(_crate(3, Vector2i(5, 2)))
	var ai: AICaptain = d["ai"]
	var before: int = ai.rng.get_state()
	assert_eq(_choose(d).target_id, 3)
	assert_eq(ai.rng.get_state(), before)


func test_ship_that_cannot_get_home_in_time_always_banks() -> void:
	var d: Dictionary = _setup(120.0)
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cargo"] = ["fish"]
	obs.own_ships[0]["cell"] = Vector2i(20, 1)
	# A rich crate right beside the ship must not tempt it.
	obs.crates.append(_crate(1, Vector2i(21, 1)))
	obs.wrecks.append({"id": 1, "tile": Vector2i(21, 2), "landing": Vector2i(21, 2),
		"cargo": [], "gold": 50, "map_piece": false})
	obs.tick = obs.duration_ticks - 20 * 14  # 14 s left, 20 tiles at speed > 1 plus 10 s
	assert_eq(_choose(d).kind, AiOption.Kind.BANK)
	assert_eq((_choose(d) as AiOption).score, OptionScorer.FORCED_BANK_SCORE)


func test_same_observation_gives_the_same_choice_twice() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.crates.append(_crate(1, Vector2i(5, 1)))
	obs.wrecks.append({"id": 1, "tile": Vector2i(9, 1), "landing": Vector2i(9, 1),
		"cargo": [], "gold": 3, "map_piece": false})
	var a: AiOption = _choose(d)
	var b: AiOption = _choose(d)
	assert_true(a.same_as(b))
	assert_eq(a.score, b.score)


func test_changing_a_weight_changes_the_choice() -> void:
	# Near crate (value 1) against a far wreck (value 6).
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.crates.append(_crate(1, Vector2i(2, 1)))
	obs.wrecks.append({"id": 1, "tile": Vector2i(25, 1), "landing": Vector2i(25, 1),
		"cargo": [], "gold": 3, "map_piece": false})
	var ai: AICaptain = d["ai"]
	ai.weights = Personality.DEFAULT.duplicate()
	ai.weights["distance_k"] = 2.0
	assert_eq(_choose(d).kind, AiOption.Kind.CRATE, "distance matters: take the near crate")
	ai.weights["distance_k"] = 0.0
	assert_eq(_choose(d).kind, AiOption.Kind.WRECK, "distance ignored: take the big wreck")


func test_nearby_rivals_lower_a_loaded_ships_score() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cargo"] = ["fish", "fish"]
	obs.own_ships[0]["cell"] = Vector2i(10, 1)
	var calm: float = _choose(d).score
	for i: int in 3:
		obs.other_ships.append({"id": 50 + i, "captain_id": 77, "ship_class": SLOOP,
			"position": Vector2(7.5, 1.5), "cargo_count": 0, "drenched": false})  # within 8 tiles of home, outside its no-shooting zone
	var threatened: AiOption = _choose(d)
	assert_lt(threatened.score, calm)
	assert_eq(threatened.risk, 1.0)


# --- think: claim command ---

func test_think_issues_a_claim_command_for_a_claim_option() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.claims.append({"island_id": 6, "owner": -1, "dock": Vector2i(7, 1)})
	var cmds: Array[Command] = (d["ai"] as AICaptain).think(obs.tick, obs)
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is ClaimCommand)
	assert_eq((cmds[0] as ClaimCommand).island_id, 6)


func test_ship_stopped_on_an_unclaimed_dock_without_an_order_gets_a_claim_command() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.claims.append({"island_id": 6, "owner": -1, "dock": Vector2i(7, 1)})
	obs.own_ships[0]["cell"] = Vector2i(7, 1)
	obs.own_ships[0]["stopped"] = true
	var cmds: Array[Command] = (d["ai"] as AICaptain).think(obs.tick, obs)
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is ClaimCommand)


func test_ship_already_holding_a_claim_order_on_the_dock_gets_no_new_command() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.claims.append({"island_id": 6, "owner": -1, "dock": Vector2i(7, 1)})
	obs.own_ships[0]["cell"] = Vector2i(7, 1)
	obs.own_ships[0]["stopped"] = true
	var ai: AICaptain = d["ai"]
	assert_eq(ai.think(obs.tick, obs).size(), 1)
	obs.own_ships[0]["has_order"] = true
	obs.own_ships[0]["has_claim_order"] = true
	obs.tick += AICaptain.DECISION_TICKS
	assert_eq(ai.think(obs.tick, obs).size(), 0)


func test_claim_is_skipped_when_travel_and_claim_work_exceed_the_time_left() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.claims.append({"island_id": 6, "owner": -1, "dock": Vector2i(20, 1)})
	assert_eq(_choose(d).kind, AiOption.Kind.CLAIM_ISLAND)
	obs.tick = obs.duration_ticks - 4 * SimConstants.TICKS_PER_SECOND
	assert_eq(_choose(d).kind, AiOption.Kind.IDLE)


func test_observed_speed_is_slowed_by_paint() -> void:
	var d: Dictionary = _setup()
	var v: Voyage = d["voyage"]
	var s: VoyageState = v.get_state()
	var clean: float = Observation.build(s, s.captains[0].id).own_ships[0]["speed"]
	s.ships[0].paint_coverage = 75
	var painted: float = Observation.build(s, s.captains[0].id).own_ships[0]["speed"]
	assert_almost_eq(painted, clean * 0.7, 0.0001)


func test_slow_painted_ship_must_bank_sooner() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cargo"] = ["fish"]
	obs.own_ships[0]["cell"] = Vector2i(20, 1)
	var speed: float = obs.own_ships[0]["speed"]
	obs.tick = obs.duration_ticks - ceili((20.0 / speed + 10.0 + 1.0) * 20.0)
	assert_ne(_choose(d).score, OptionScorer.FORCED_BANK_SCORE, "clean ship has time")
	obs.own_ships[0]["speed"] = speed * 0.7
	assert_eq(_choose(d).score, OptionScorer.FORCED_BANK_SCORE, "painted ship does not")


func test_rivals_inside_the_home_zone_are_no_threat() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.crates.append(_crate(1, Vector2i(10, 1)))
	obs.other_ships.append({"id": 50, "captain_id": 77, "ship_class": SLOOP,
		"position": Vector2(2.5, 1.5), "cargo_count": 0, "drenched": false})
	assert_eq(_choose(d).risk, 0.0, "a rival in the home zone cannot shoot")
	obs.other_ships[0]["position"] = Vector2(15.5, 1.5)
	assert_gt(_choose(d).risk, 0.0)


func _time_left_for_near_crate(obs: Observation, extra_s: float) -> void:
	# Ship at (10,1): near crate 1 step out, 11 back; far crate (25,1).
	var speed: float = obs.own_ships[0]["speed"]
	obs.own_ships[0]["cell"] = Vector2i(10, 1)
	var left_s: float = 12.0 / speed + 10.0 + extra_s
	obs.tick = obs.duration_ticks - ceili(left_s * 20.0)


func test_pickup_filter_takes_the_near_crate_and_ignores_the_far_one() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.crates.append(_crate(1, Vector2i(11, 1)))
	obs.crates.append(_crate(2, Vector2i(25, 1)))
	_time_left_for_near_crate(obs, 1.0)
	var options: Array[AiOption] = (d["ai"] as AICaptain).build_options(_view(d), obs, {})
	assert_eq(options.size(), 1)
	assert_eq(options[0].target_id, 1)
	obs.crates.remove_at(0)
	assert_eq(_choose(d).kind, AiOption.Kind.IDLE, "only the far crate is left: no time")


func test_pickup_filter_counts_the_work_time_of_a_wood_crate() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var wood: Dictionary = _crate(1, Vector2i(11, 1))
	wood["kind"] = "wood"
	obs.crates.append(wood)
	_time_left_for_near_crate(obs, 1.0)  # fish would fit; the 2 s fetch does not
	assert_eq(_choose(d).kind, AiOption.Kind.IDLE)


func test_full_ship_gets_no_wreck_option_for_a_wreck_holding_only_items() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cargo"] = ["wood", "wood", "wood"]
	obs.wrecks.append({"id": 1, "tile": Vector2i(6, 1), "landing": Vector2i(6, 1),
		"cargo": ["fish", "fish"], "gold": 0, "map_piece": false})
	for o: AiOption in (d["ai"] as AICaptain).build_options(_view(d), obs, {}):
		assert_ne(o.kind, AiOption.Kind.WRECK)


# --- minimum-load bank rule (M3-T19) ---

func _bank_kinds(d: Dictionary) -> Array:
	var out: Array = []
	for o: AiOption in (d["ai"] as AICaptain).build_options(_view(d), d["obs"], {}):
		out.append(o.kind)
	return out


## Ship at (10,1) with `items` fish and a crate at (12,1) to go for instead.
func _loaded_with_a_crate_near(items: int) -> Dictionary:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	var cargo: Array = []
	for i: int in items:
		cargo.append("fish")
	obs.own_ships[0]["cargo"] = cargo
	obs.own_ships[0]["cell"] = Vector2i(10, 1)
	obs.crates.append(_crate(1, Vector2i(12, 1)))
	return d


func test_bank_allowed_from_exactly_the_minimum_load() -> void:
	var lots_of_time: float = 1000.0
	assert_true(OptionScorer.bank_allowed(OptionScorer.BANK_MIN_LOAD, 10, 1.0, lots_of_time))
	assert_false(OptionScorer.bank_allowed(OptionScorer.BANK_MIN_LOAD - 0.01, 10, 1.0,
			lots_of_time))


func test_bank_min_load_is_a_personality_rule_with_a_default() -> void:
	assert_eq(OptionScorer.bank_min_load({}), OptionScorer.BANK_MIN_LOAD)
	assert_eq(OptionScorer.bank_min_load(Personality.by_name("bully")), OptionScorer.BANK_MIN_LOAD)
	assert_eq(OptionScorer.bank_min_load(Personality.by_name("turtle")), 2.0)
	var turtle: Dictionary = Personality.by_name("turtle")
	assert_true(OptionScorer.bank_allowed(2.0, 10, 1.0, 1000.0, turtle))
	assert_false(OptionScorer.bank_allowed(1.99, 10, 1.0, 1000.0, turtle))


func test_bank_time_is_short_below_the_factor_times_the_trip_home() -> void:
	# 10 tiles at 1 tile/s: a 10 s trip, short below BANK_TIME_SHORT_FACTOR trips.
	var limit: float = 10.0 * OptionScorer.BANK_TIME_SHORT_FACTOR
	assert_false(OptionScorer.bank_time_short(10, 1.0, limit))
	assert_true(OptionScorer.bank_time_short(10, 1.0, limit - 0.01))
	assert_true(OptionScorer.bank_allowed(1.0, 10, 1.0, limit - 0.01))
	assert_false(OptionScorer.bank_allowed(1.0, 10, 1.0, limit))


func test_light_load_is_not_banked_while_there_is_something_else_to_do() -> void:
	var d: Dictionary = _loaded_with_a_crate_near(2)
	assert_false(_bank_kinds(d).has(AiOption.Kind.BANK))
	assert_eq(_choose(d).kind, AiOption.Kind.CRATE)


func test_minimum_load_is_banked() -> void:
	var d: Dictionary = _loaded_with_a_crate_near(2)
	(d["obs"] as Observation).own_ships[0]["purse"] = 1  # 2 items + 1 gold = 3
	assert_true(_bank_kinds(d).has(AiOption.Kind.BANK))


func test_light_load_is_banked_when_time_is_short() -> void:
	var d: Dictionary = _loaded_with_a_crate_near(1)
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cell"] = Vector2i(25, 1)
	obs.crates[0]["landing"] = Vector2i(27, 1)
	var speed: float = obs.own_ships[0]["speed"]
	# 25 tiles home: short below 3 trips, forced only below 1 trip plus 10 s.
	var trip_s: float = 25.0 / speed
	var short_ticks: int = int(trip_s * OptionScorer.BANK_TIME_SHORT_FACTOR
			* SimConstants.TICKS_PER_SECOND)
	obs.tick = obs.duration_ticks - short_ticks - 20  # 1 s more than 3 trips
	assert_false(_bank_kinds(d).has(AiOption.Kind.BANK), "time is not short yet")
	obs.tick = obs.duration_ticks - short_ticks + 20  # 1 s less
	assert_false(OptionScorer.forced_bank(25, speed,
			float(short_ticks - 20) / SimConstants.TICKS_PER_SECOND), "not forced yet")
	assert_true(_bank_kinds(d).has(AiOption.Kind.BANK))


func test_light_load_with_nothing_else_to_do_is_banked_not_left_idling() -> void:
	var d: Dictionary = _loaded_with_a_crate_near(1)
	(d["obs"] as Observation).crates.clear()
	assert_eq(_choose(d).kind, AiOption.Kind.BANK)


func test_ship_on_the_home_dock_keeps_banking_a_light_load() -> void:
	var d: Dictionary = _loaded_with_a_crate_near(1)
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cell"] = obs.home_dock
	assert_true(_bank_kinds(d).has(AiOption.Kind.BANK), "it is already unloading")
